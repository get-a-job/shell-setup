# Personal shell setup

[![CI](https://github.com/get-a-job/shell-setup/actions/workflows/ci.yml/badge.svg)](https://github.com/get-a-job/shell-setup/actions/workflows/ci.yml)

Bring a familiar Zsh and Vim setup to your Mac, Ubuntu machines, and interactive SSH sessions. The project keeps personal shell configuration in one place so you can use it independently of machine provisioning.

## What you get

- **Prompts** with the current directory, hostname, and Git branch and status, refreshed in the background. macOS uses **Cobalt2** and Ubuntu uses **Agnoster**.
- **Command-line assistance** with history-based autosuggestions, syntax highlighting, spelling correction, and Tab completion that treats hyphens and underscores alike.
- **Oh My Zsh plugins** for coloured man pages and Git aliases, plus `zsh-autosuggestions` and `zsh-syntax-highlighting`. macOS also enables the `macos` plugin for Finder and terminal shortcuts.
- **Vim defaults** with syntax highlighting, line numbers, and four-space indentation.

## Quick start

| Platform | Prepare |
| --- | --- |
| macOS on Apple silicon or Intel | Use system Bash, Zsh, and Vim. Make Git and Python 3 available, for example through Apple's Command Line Tools. |
| Ubuntu 26.04 LTS on amd64 or arm64 | Run `sudo apt update` and `sudo apt install bash git zsh vim python3 man-db less`. |

From a local checkout or a [transferred copy](docs/install-and-deploy.md#deploy-and-update), run as your regular user:

```sh
./install.sh
zsh
```

The first install fetches Oh My Zsh and two plugins from public GitHub. If your existing `.zshrc` configures development tools or a container environment, use `./install.sh --overlay` instead. See [installation modes and recovery](docs/install-and-deploy.md#installation-modes). Select Zsh as your login shell separately if desired.

Use the same setup on local machines, remote Ubuntu hosts, and VMs. The [VS Code Dev Containers guide](docs/dev-containers.md) describes an integration that still awaits end-to-end verification.

## Interactive tutorial

**[Open the terminal tutorial](tutorial/index.html)** for eight hands-on lessons on Zsh, Git aliases, Vim, and optional tools. Double-click `tutorial/index.html` in your checkout, or run `open tutorial/index.html` on macOS or `xdg-open tutorial/index.html` on Ubuntu with a desktop session. The page needs no local server.

Optional utilities such as `tree`, `tldr`, and `htop` on macOS, and `htop` or an existing `neofetch` on Ubuntu, are supplied separately.

## Local customisation

Put machine-specific settings in the [local hooks](docs/install-and-deploy.md#local-customisation), under `~/.config/shell-setup` by default. Use `before.zsh` for theme or plugin overrides, `after.zsh` for aliases or external runtime setup, and `after.vim` for editor preferences.

## Testing

GitHub Actions runs the suite on pushes, pull requests, and manual dispatch on Ubuntu 24.04, Ubuntu 26.04 and macOS 15. The latter two run on both architectures. With the prerequisites and public GitHub access, run the same suite locally:

```sh
bash tests/run.sh
```

The suite uses a temporary home. See the [verification guide](docs/testing.md) for the manual checklist, local workflow validation with actionlint, Ubuntu ARM64 with act, and recorded results.

## Documentation

| Guide | Covers |
| --- | --- |
| [Install, deploy, and restore](docs/install-and-deploy.md) | Dotfile conflicts, migration, local hooks, updates, rsync, restoration, and provisioning |
| [Desired state](docs/desired-state.md) | Expected behaviour, platform differences, and configuration boundaries |
| [VS Code Dev Containers](docs/dev-containers.md) | Private dotfiles integration, SSH agent forwarding, and a local-checkout alternative |
| [Verification](docs/testing.md) | Automated coverage, manual checks, and known verification gaps |
