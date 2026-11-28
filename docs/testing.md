# Verification

## Automated checks

Run `bash tests/run.sh` with the [prerequisites](../README.md#quick-start) and public GitHub access. The suite uses a temporary home with spaces in its path. On failure it prints the failed command or assertion and any captured output.

The suite checks Bash and Zsh syntax, both platform fragments, preservation of regular files and dangling links, protection of an unmanaged installation directory, dependency validation, repeated installation, and installation of changed files from a directory without Git metadata. It checks interactive Zsh and the exact plugin list, completion and correction settings, prompt context, Vim settings, local hooks, non-interactive startup, configuration boundaries, a separate `ZDOTDIR`, and manual file restoration. Overlay scenarios cover a fresh install and a preconfigured home with representative SDK and Node init hooks, PATH-provided tools, aliases, an existing Oh My Zsh instance, and a custom history path.

The Git prompt tests launch an actual interactive Zsh under a controlling pseudo-terminal. They verify the rendered prompt, command input during slow and hung Git operations, clean and dirty states, branch changes, detached HEAD, failed Git, repository navigation, and worker cleanup on timeout and shell exit. The suite also checks prompt rendering in overlay mode with an existing Oh My Zsh installation.

## GitHub Actions

The [CI workflow](../.github/workflows/ci.yml) runs the same suite on pushes, pull requests, and manual dispatch. Its matrix covers `ubuntu-24.04`, `ubuntu-26.04`, `ubuntu-26.04-arm`, `macos-15`, and `macos-15-intel`. Ubuntu installs Zsh, Vim, and Python 3, and macOS uses the runner's tools. Every job clones the public upstream dependencies. A failure on one runner leaves the other jobs running.

Ubuntu's system Zsh startup runs `compinit` before the project configuration loads. In a headless job, an insecure completion directory can trigger a confirmation prompt with no terminal to read from. The suite uses `zsh -ic` to exercise interactive startup and treats any startup output as a failure. On failure it also reports the Zsh version and audits the default completion path, showing permissions and ownership for flagged paths. [Zsh completion security audit](https://github.com/zsh-users/zsh/blob/master/Completion/compaudit)

The Ubuntu prerequisites step removes group and other write access from writable directories under `/usr/share/zsh` and `/usr/local/share/zsh`, if present. The earlier fix covered only `/usr/share/zsh` itself. Removing group write clears write from the Linux access ACL mask when present, so the ACL can stay in place. [Linux ACL permissions](https://man7.org/linux/man-pages/man5/acl.5.html)

Validate the workflow locally with `actionlint .github/workflows/ci.yml`. Version 1.7.12 predates the Ubuntu 26.04 labels. Local validation passed with a temporary actionlint configuration that recognises both labels. [GitHub-hosted runner labels](https://docs.github.com/en/actions/reference/runners/github-hosted-runners)

### Ubuntu ARM64 with act

From the repository root, set `ACT_UBUNTU_ARM64_IMAGE` to your Ubuntu 26.04 ARM64 runner image. Use an image with the tools needed by the workflow, including Bash, Git, Node.js 24 for checkout, sudo, CA certificates, and `runuser` from util-linux.

```sh
act push -W .github/workflows/ci.yml -j test \
  --matrix runner:ubuntu-26.04-arm --container-architecture linux/arm64 \
  -P "ubuntu-26.04-arm=${ACT_UBUNTU_ARM64_IMAGE:?Set an Ubuntu 26.04 ARM64 runner image}"
```

If the Linux container starts as root, the test harness stages the files it needs and runs the suite as the existing unprivileged `nobody` account. The installer still rejects root, and a non-root test invocation runs directly.

### Executed

- **Asynchronous Git prompt** — the full suite, including controlling-PTY tests, passed on native macOS arm64, in a disposable Ubuntu 24.04 ARM64 container, and on Ubuntu 26.04 ARM64 through act. Those tests include real Git repositories plus injected delays and failures. The original host-mounted Dev Container workspace and the hosted CI matrix have yet to be verified with the new prompt.
- **Overlay and standalone** — the full suite passed on native macOS arm64 and in a disposable Ubuntu 24.04 ARM64 container with upstream clones. The preconfigured fixture used representative startup hooks and a PATH-provided development command. It exercised preservation of those hooks and the command, reuse of Oh My Zsh without loading it twice, repeat installation, and backup restoration.
- **Bind-mounted history** — on Ubuntu 24.04 ARM64, an overlay shell detected a Docker file bind mount, saved a history entry with `fc -W`, and preserved the file's inode and mount. The ordinary-file fixture retained copy-based saves.
- **Completion startup investigation** — [hosted run metadata](https://github.com/get-a-job/shell-setup/actions/runs/46190169142) showed both Ubuntu jobs failed and both macOS jobs passed. Step log downloads required authentication, so the exact hosted paths remain unknown. A disposable Ubuntu 26.04 ARM64 container reproduced the abort with writable directories in both completion trees. The test reported both paths and passed after the CI permission fix.
- **Ubuntu 26.04 ARM64 via act** — the updated workflow passed using the local `ghcr.io/catthehacker/ubuntu:act-26.04` image and public dependency clones.
- **macOS arm64 with public upstream clones** — the full suite passed after the Linux root-container support was added.
- **macOS arm64** — all automated checks passed with real Bash, Zsh, Vim, and Git. A temporary test wrapper redirected the three public clone URLs to local repositories at Oh My Zsh `87aa1a9`, autosuggestions `c3d4e57`, and syntax highlighting `e0165ea`. Git performed real shallow clones into the isolated home. No wrapper or dependency bundle is part of the project.
- The old conflict-test failure was reproduced. A missing colorizer caused the old installer to exit before checking the existing dotfiles. The revised test verifies both conflict messages and prints installer output if either diagnostic is missing.

### Outstanding

- Verify the new Ubuntu 24.04 job and overlay checks on the hosted matrix. Verify built-in VS Code dotfiles setup against a real development container. Run the manual checklist on a fresh, snapshotted Ubuntu 26.04 LTS VirtualBox VM.
- Verify rsync transfer, normal Vim startup, prompt rendering, live keypresses, and interactive and non-interactive SSH. The automated Vim check explicitly loads the installed path in Ex mode.

## Manual integration checklist

Use a fresh Ubuntu VM snapshot or an isolated macOS account. Record the OS build, architecture, terminal client, Zsh version, and dependency revisions.

- [ ] Select a Git version, export it and transfer it with rsync. Install and rerun the installer. Deploy a second version, then redeploy the first from Git.
- [ ] Check Cobalt2 on macOS and Agnoster on Ubuntu. Verify segment glyphs and colours in the terminal client, the current directory and short hostname.
- [ ] In a disposable Git repository, verify branch, dirty, clean and detached states.
- [ ] Tab-complete a command and a path. Create `sample_file`, then type `ls sample-f` and press Tab. Execute a distinctive command and retype its prefix to check autosuggestions. Compare highlighting of valid and invalid commands before pressing Enter.
- [ ] Mistype a command and verify Zsh offers correction. Open `man ls` and check coloured headings or emphasis.
- [ ] Open a file with ordinary `vim`. Verify syntax, line numbers, and four-space indentation. Verify a local `after.vim` override if used.
- [ ] Use an interactive SSH session to the test VM to verify host, directory, colours, and completion. Run a non-interactive SSH command and verify output is free of prompt or hook output.
- [ ] Check local runtime hooks where present and verify service environment variables are absent from ordinary startup.
- [ ] Confirm pre-existing dotfiles are reported as conflicts. Back up the originals, install, then remove the managed links and restore the originals as described in the README.
