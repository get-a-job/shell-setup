# Personal shell setup

[![CI](https://github.com/get-a-job/shell-setup/actions/workflows/ci.yml/badge.svg)](https://github.com/get-a-job/shell-setup/actions/workflows/ci.yml)

Install a personal Zsh and Vim setup on macOS or Ubuntu 26.04 LTS on amd64 or arm64. See the [desired state](docs/desired-state.md) and [verification checklist](docs/testing.md).

## Interactive tutorial

**[Open the terminal tutorial](tutorial/index.html)** for eight hands-on lessons on Zsh, Git aliases, Vim, and optional tools.

Open `tutorial/index.html` in your browser from a local checkout. Double-click the file, or run `open tutorial/index.html` on macOS or `xdg-open tutorial/index.html` on Ubuntu with a desktop session. The page needs no local server.

## Install

1. Make Bash, Git, Zsh, and Vim available on the target user's PATH. On Ubuntu, install prerequisites separately with `sudo apt install zsh git vim man-db less`. On macOS, system Zsh and Vim work, and Git is available with the Command Line Tools. Optional utilities are `tree`, `tldr`, and `htop` on macOS, and `htop` and any existing `neofetch` on Ubuntu.
2. From a checkout or transferred directory, run `./install.sh` as the target user. On the first install it clones Oh My Zsh and two plugins from public GitHub.
3. Start a new Zsh session. Select Zsh as your login shell separately if needed.

The installer copies the supplied configuration into `~/.shell-setup` and links `.zshrc` and `.vimrc` to it. Vim uses `$HOME/.vimrc`. Zsh uses an exported `ZDOTDIR` when present and otherwise uses `$HOME`. If `.zshenv` sets `ZDOTDIR`, export the same value when you install.

Existing files, directories, and unrelated symlinks are reported as conflicts. Move each conflicting dotfile to an unused backup name, such as `.zshrc.before-shell-setup` or `.vimrc.before-shell-setup`, then retry. If you used the previous installer, move aside its dotfile links and its entire `~/.shell-setup` directory before installing. Retain all of them for restoration.

## Deploy and update

Use Git to choose which files to deploy. For example, export a tag or commit on your workstation with `git archive <ref> | tar -x -C <staging-directory>`, using an empty staging directory. From the staging directory or checkout, transfer the files:

```sh
rsync -a --exclude='/.git' ./ user@test-vm:~/shell-setup-staging/
```

Run `./install.sh` in the transferred directory. The target needs access to the public dependency repositories on first install. A private project checkout can stay on the workstation.

For updates, rerun `./install.sh` with the desired files. It replaces the managed copies and reuses the existing dependency checkouts. Put your customisations in local hooks, since updates overwrite edits made directly to the managed copies. If a dependency checkout is incomplete, move that checkout to an unused backup path and rerun the installer.

## Restore

To restore an earlier project version, check out or export that version with Git and rerun the installer. To restore your pre-install configuration, check the targets with `readlink` and remove only the installer-created links to `~/.shell-setup/zshrc` and `~/.shell-setup/vimrc`. Use the same `ZDOTDIR` for `.zshrc` that you used during installation. Move your backups back to their original names. If restoring the previous installer, also put its installation directory back. Once the links are removed, you can move the managed directory aside. Start a new Zsh session and reopen Vim.

## Local customisation

Put your files in `${XDG_CONFIG_HOME:-$HOME/.config}/shell-setup`, or set an absolute `SHELL_SETUP_LOCAL_DIR` before startup.

- `before.zsh` runs after the platform defaults and before Oh My Zsh loads. Use it to override the theme, options, or plugin list.
- `after.zsh` runs after Oh My Zsh. Use it for aliases or to load a trusted external interactive runtime setup.
- `after.vim` runs after the Vim defaults.

For example, a local `after.zsh` can load the runtime setup maintained by the macOS provisioning project:

```zsh
if [[ $OSTYPE == darwin* && -r "$HOME/.config/dev-runtime/interactive.zsh" ]]; then
  source "$HOME/.config/dev-runtime/interactive.zsh"
fi
```

Keep virtualenvwrapper, chruby, and NVM configuration in that external file. Use application or operator entry points for service and infrastructure environments. The local hooks also run in interactive SSH sessions.

## Provisioning integration

Provisioners prepare packages, transfer the selected project files, and run the installer as the target user. Login-shell selection, terminal profiles, development runtimes, and machine settings stay in their respective projects. When adopting this setup, retire provisioning steps that overwrite the shell files or append per-host service environments.
