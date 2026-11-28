# Install, deploy, and restore

Start with the platform commands in the [README quick start](../README.md#quick-start). Use this guide when bringing an existing setup across, deploying to another machine, or restoring an earlier configuration.

## Install locations and conflicts

The installer copies the supplied configuration into `~/.shell-setup` and links `.zshrc` and `.vimrc` to it. Vim uses `$HOME/.vimrc`. Zsh uses an exported `ZDOTDIR` when present and otherwise uses `$HOME`. If `.zshenv` sets `ZDOTDIR`, export the same value when you install.

Existing files, directories, and unrelated symlinks are reported as conflicts. Move each conflicting dotfile to an unused backup name, such as `.zshrc.before-shell-setup` or `.vimrc.before-shell-setup`, then retry.

### Migrate from the previous installer

If you used the previous installer, move aside its dotfile links and its entire `~/.shell-setup` directory before installing. Retain all of them for restoration.

## Deploy and update

Use Git to choose which files to deploy. To stage a selected revision on your workstation, replace `HEAD` with the desired tag or commit:

```sh
staging_dir=$(mktemp -d)
git archive HEAD | tar -xf - -C "$staging_dir"
cd "$staging_dir"
```

From the staging directory or checkout, transfer the files. Substitute your target user and host for `user@test-vm`:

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

For VS Code, see [Dev Containers](dev-containers.md) for user-level dotfiles setup, SSH agent forwarding, and installation from a local checkout.
