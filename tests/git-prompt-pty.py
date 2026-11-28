"""Exercise the installed shell through a controlling terminal."""

import errno
import fcntl
import os
from pathlib import Path
import pty
import select
import shlex
import shutil
import signal
import struct
import subprocess
import sys
import tempfile
import termios
import time

GIT = shutil.which("git")
ZSH = shutil.which("zsh")


class Terminal:
    def __init__(self, cwd, environment):
        self.pid, self.fd = pty.fork()
        if self.pid == 0:
            fcntl.ioctl(0, termios.TIOCSWINSZ, struct.pack("HHHH", 30, 120, 0, 0))
            os.chdir(cwd)
            os.execve(ZSH, [ZSH, "-i"], environment)
        self.output = b""
        self.reaped = False

    def send(self, command):
        os.write(self.fd, (command + "\n").encode())

    def expect(self, marker, seconds=6, absent=None):
        marker = marker.encode()
        deadline = time.monotonic() + seconds
        while marker not in self.output:
            remaining = deadline - time.monotonic()
            if remaining <= 0 or not select.select([self.fd], [], [], remaining)[0]:
                raise AssertionError(f"Timed out waiting for {marker!r}: {self.output[-5000:]!r}")
            try:
                self.output += os.read(self.fd, 4096)
            except OSError as error:
                if error.errno != errno.EIO:
                    raise
                raise AssertionError(f"Zsh exited before {marker!r}: {self.output[-5000:]!r}") from error
        before, self.output = self.output.split(marker, 1)
        if absent and absent.encode() in before:
            raise AssertionError(f"Unexpected stale prompt {absent!r}: {before!r}")
        return before

    def wait_for(self, predicate, detail):
        def check():
            if select.select([self.fd], [], [], 0)[0]:
                try:
                    self.output += os.read(self.fd, 4096)
                except OSError as error:
                    if error.errno != errno.EIO:
                        raise
            return predicate()

        try:
            wait_for(check, detail)
        except AssertionError as error:
            raise AssertionError(f"{error}: {self.output[-5000:]!r}") from error

    def wait_for_exit(self):
        def exited():
            if not self.reaped:
                self.reaped = bool(os.waitpid(self.pid, os.WNOHANG)[0])
            return self.reaped

        self.wait_for(exited, "interactive Zsh to exit")

    def close(self):
        try:
            if not self.reaped:
                os.kill(self.pid, signal.SIGKILL)
                os.waitpid(self.pid, 0)
        finally:
            os.close(self.fd)


def wait_for(predicate, detail, seconds=6):
    deadline = time.monotonic() + seconds
    while not predicate():
        if time.monotonic() >= deadline:
            raise AssertionError(f"Timed out waiting for {detail}")
        time.sleep(0.025)


def git(directory, *args):
    return subprocess.check_output([GIT, "-C", str(directory), *args], stderr=subprocess.PIPE).strip()


def repository(directory, branch):
    directory.mkdir()
    git(directory, "init", "-b", branch)
    (directory / "tracked").write_text("original\n")
    git(directory, "add", "tracked")
    git(directory, "-c", "user.name=Prompt Test", "-c", "user.email=prompt@example.invalid", "commit", "-m", "fixture")


def test(root, smoke):
    for name, branch in (
        ("repo-one", "first-branch"),
        ("repo-two", "next-branch"),
        ("repo-slow", "late-branch"),
        ("repo-fail", "failed-branch"),
        ("repo-hang", "stalled-branch"),
    ):
        repository(root / name, branch)
    plain = root / "plain-directory"
    plain.mkdir()
    bin_dir = root / "bin"
    bin_dir.mkdir()
    log = root / "git-processes"
    stub = bin_dir / "git"
    stub.write_text(f"""#!{sys.executable}
import os
from pathlib import Path
import signal
import sys
import time

args = sys.argv[1:]
name = Path.cwd().name
if args[:3] == ["-c", "core.fsmonitor=false", "status"]:
    with open({str(log)!r}, "a") as log:
        print(name, os.getpid(), file=log)
    if name == "repo-slow":
        time.sleep(1)
    elif name == "repo-fail":
        sys.exit(72)
    elif name == "repo-hang":
        signal.signal(signal.SIGTERM, signal.SIG_IGN)
        time.sleep(30)
os.execv({GIT!r}, [{GIT!r}, *args])
""")
    stub.chmod(0o700)
    environment = dict(os.environ, PATH=f"{bin_dir}:{os.environ['PATH']}", TERM="xterm-256color")
    terminal = Terminal(root / "repo-one" if smoke else plain, environment)

    def cd(name):
        terminal.send(f"cd -- {shlex.quote(str(root / name))}")

    def statuses(name):
        if not log.exists():
            return []
        return [
            int(pid)
            for cwd, pid in (line.split() for line in log.read_text().splitlines())
            if cwd == name
        ]

    try:
        if smoke:
            terminal.expect("first-branch")
            return

        terminal.expect("plain-directory", absent="Git ?")
        terminal.send("print -- READY''PLAIN")
        terminal.expect("READYPLAIN", absent="Git ?")
        cd("repo-one")
        terminal.expect(" first-branch", absent="Git ?")
        clean_suffix = terminal.expect("")
        assert not any(mark.encode() in clean_suffix for mark in ("?", "±", "✚")), clean_suffix
        # Rapid shell commands should reuse the completed snapshot.
        terminal.send("print -- CACHE''CHECK")
        terminal.expect("CACHECHECK")
        assert len(statuses("repo-one")) == 1, statuses("repo-one")

        untracked = root / "repo-one" / "untracked"
        untracked.touch()
        terminal.send("git diff --quiet")
        terminal.expect("first-branch ±")
        untracked.unlink()
        (root / "repo-one" / "tracked").write_text("modified\n")
        terminal.send("git add tracked")
        terminal.expect("first-branch")
        terminal.expect("✚" if sys.platform != "darwin" else "±")
        terminal.send("git switch -c second-branch")
        terminal.expect(" second-branch")
        oid = git(root / "repo-one", "rev-parse", "--short", "HEAD").decode()
        terminal.send("git switch --detach HEAD")
        terminal.expect(f"➦ {oid}")

        cd("repo-slow")
        terminal.wait_for(lambda: statuses("repo-slow"), "slow status to start")
        cd("repo-two")
        terminal.send("print -- STILL''RESPONSIVE")
        terminal.expect("STILLRESPONSIVE", seconds=1.5, absent="late-branch")
        terminal.expect("next-branch", absent="late-branch")
        cd("repo-slow")
        terminal.send("print -- SLOW''INPUT")
        terminal.expect("SLOWINPUT", seconds=1.5, absent="next-branch")
        terminal.expect("late-branch")

        cd("repo-fail")
        terminal.expect("failed-branch ?", absent="late-branch")
        cd("repo-hang")
        terminal.wait_for(lambda: statuses("repo-hang"), "hung status to start")
        terminal.send("print -- INPUT''WORKS")
        terminal.expect("INPUTWORKS", seconds=1.5, absent="failed-branch")
        terminal.expect("stalled-branch ?", seconds=5)
        pid, = statuses("repo-hang")
        assert not running(pid), f"Git process {pid} survived the timeout"

        cd("repo-two")
        terminal.expect("next-branch", absent="stalled-branch")
        cd("repo-hang")
        terminal.wait_for(lambda: len(statuses("repo-hang")) == 2, "second hung status to start")
        terminal.send("exit")
        terminal.wait_for_exit()
        wait_for(lambda: not running(statuses("repo-hang")[-1]), "Git cleanup after Zsh exits")
    finally:
        terminal.close()


def running(pid):
    try:
        os.kill(pid, 0)
        return True
    except ProcessLookupError:
        return False


with tempfile.TemporaryDirectory(prefix="git-prompt-pty-") as directory:
    smoke = "--smoke" in sys.argv
    test(Path(directory), smoke)
print("PASS: interactive Git prompt (overlay)" if smoke else "PASS: interactive Git prompt, latency and Git process cleanup")
