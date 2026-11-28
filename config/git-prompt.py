"""Collect one bounded Git prompt snapshot off the interactive Zsh process."""

import os
import signal
import subprocess
import sys
import time

parent = int(sys.argv[1])
git = sys.argv[2]
environment = dict(os.environ, LC_ALL="C", GIT_OPTIONAL_LOCKS="0", GIT_TERMINAL_PROMPT="0")


def query(*args, seconds=2):
    if os.getppid() != parent:
        sys.exit(0)
    deadline = time.monotonic() + seconds
    try:
        process = subprocess.Popen(
            [git, "-c", "core.fsmonitor=false", *args],
            stdin=subprocess.DEVNULL,
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            env=environment,
            start_new_session=True,
        )
    except OSError:
        return -1, b"", b""

    try:
        while os.getppid() == parent:
            remaining = deadline - time.monotonic()
            if remaining <= 0:
                break
            try:
                out, err = process.communicate(timeout=min(remaining, 0.2))
                return process.returncode, out, err
            except subprocess.TimeoutExpired:
                continue
    finally:
        if process.returncode is None:
            try:
                os.killpg(process.pid, signal.SIGKILL)
            except ProcessLookupError:
                pass
            # Keep the slot occupied if the kernel has not released Git yet.
            process.wait()
    return -1, b"", b""


def snapshot():
    code, hidden, _ = query("config", "--get", "oh-my-zsh.hide-status", seconds=0.5)
    if code == 0 and hidden.strip() == b"1":
        return "none", "", "", ""
    if code not in (0, 1):
        return "unknown", "", "", ""

    count = "--ahead-behind" if sys.argv[3] == "true" else "--no-ahead-behind"
    code, output, error = query("status", "--porcelain=v2", "--branch", count, "-z", "--untracked-files=normal")
    if code != 0:
        if b"not a git repository" in error or b"must be run in a work tree" in error:
            return "none", "", "", ""
        _, ref, _ = query("rev-parse", "--is-inside-work-tree", "--abbrev-ref", "HEAD", seconds=0.5)
        lines = ref.splitlines()
        branch = lines[1] if len(lines) == 2 and lines[0] == b"true" else b""
        return "unknown", branch if branch != b"HEAD" else b"", "", ""

    headers = {}
    staged = unstaged = False
    records = iter(output.split(b"\0"))
    for record in records:
        if record.startswith(b"# "):
            key, _, value = record[2:].partition(b" ")
            headers[key] = value
        elif record[:2] in (b"1 ", b"2 ", b"u "):
            staged |= record[2:3] != b"."
            unstaged |= record[3:4] != b"."
            if record.startswith(b"2 "):
                next(records, None)  # The old pathname is a separate NUL record.
        elif record.startswith(b"? "):
            unstaged = True
        elif record:
            return "unknown", "", "", ""

    branch = headers.get(b"branch.head")
    if not branch:
        return "unknown", "", "", ""
    detached = branch == b"(detached)"
    if detached:
        branch = headers.get(b"branch.oid", b"")[:7]
        if not branch:
            return "unknown", "", "", ""
    divergence = headers.get(b"branch.ab", b"+0 -0").split()
    arrow = ""
    if len(divergence) == 2 and all(n[1:].isdigit() for n in divergence):
        ahead, behind = (int(n[1:]) for n in divergence)
        arrow = "⇅" if ahead and behind else "↱" if ahead else "↰" if behind else ""
    if detached:
        arrow = "➦"
    if error.strip():
        return "unknown", branch, "", arrow
    marks = ("±" if unstaged else "") + ("✚" if staged else "")
    return "dirty" if marks else "clean", branch, marks, arrow


state, branch, marks, arrow = snapshot()
if isinstance(branch, bytes):
    branch = branch.decode("utf-8", errors="replace")
branch = "".join(c if c.isprintable() else "?" for c in branch[:160])
if os.getppid() == parent:
    try:
        print("\x1f".join((state, branch, marks, arrow)), flush=True)
    except BrokenPipeError:
        pass
