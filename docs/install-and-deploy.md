# Install, deploy, and restore

Start with the platform commands in the [README quick start](../README.md#quick-start). Use this guide when bringing an existing setup across, deploying to another machine, or restoring an earlier configuration.

## Installation modes

| Mode | Command | Use it when |
| --- | --- | --- |
| Standalone | `./install.sh` | You want the project to manage your Zsh and Vim entry points. |
| Overlay | `./install.sh --overlay` | Your existing `.zshrc` sets up development tools, environment variables or hooks that should still run. |

Both modes run as the target user. For tools that accept an installer filename, use `install-overlay.sh` for overlay mode.

### Overlay behaviour and limitations

The installer adds one marked source line at the end of a regular `.zshrc`, or creates a regular file if it is absent. The first installation backs up an existing file to `.zshrc.before-shell-setup-overlay` in the same directory. Rerunning updates the project files without adding another line or rewriting that backup. An unmanaged Vim configuration stays in place. Vim defaults are linked if there is no existing Vim entry point.

The original startup runs first, including any existing SDKMAN, NVM, PATH and custom setup. If it already loaded Oh My Zsh, the overlay keeps that instance, its custom directory, and its active plugins. Otherwise the overlay uses an existing installation at `$ZSH` or `~/.oh-my-zsh` when available, or boots the managed one. The overlay adds missing project plugins, preserves existing alias definitions, and applies the platform prompt, spelling correction and completion matcher. Existing prompt hooks can still run later in the session. The overlay is intended for regular interactive startup files that reach the marked line and for standard Oh My Zsh initialization. Startup files that exit early or start Oh My Zsh asynchronously need their owner to choose the integration point.

An existing symlink or non-regular `.zshrc` is reported as a conflict. If `.zshrc` itself is a file mount, the installer cannot replace that mount point. Use a writable startup file or manage the marked source line in the file's original provisioning. Avoid switching modes over an existing managed entry point. Restore or back up that entry point first.

### Individually mounted history files

The installer never edits or replaces history files. In overlay mode, after startup has selected `HISTFILE`, the overlay checks whether that file itself is a mount point using Linux's `mountpoint` from util-linux. When it is, the overlay unsets `HIST_SAVE_BY_COPY` for that session. Zsh normally writes a replacement file and renames it over the old one, which a file bind mount prevents. With the option unset, Zsh rewrites in place. This loses the protection of a replacement file if a write is interrupted. Ordinary history files and files inside mounted directories keep their existing option. If your container lacks `mountpoint`, you can put `unsetopt HIST_SAVE_BY_COPY` in the container's local `after.zsh` for a known file mount. [Zsh history options](https://zsh.sourceforge.io/Doc/Release/Options.html#History)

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

For updates, rerun the installer in the same mode with the desired files. It replaces the managed copies and reuses the existing dependency checkouts. Put your customisations in local hooks, since updates overwrite edits made directly to the managed copies. If a dependency checkout is incomplete, move that checkout to an unused backup path and rerun the installer.

## Restore

To restore an earlier project version, check out or export that version with Git and rerun the installer in the same mode.

**Overlay:** Remove only the line ending with `# shell-setup overlay` from the active `.zshrc` to keep edits made since installation. Alternatively, save the current file separately and restore `.zshrc.before-shell-setup-overlay` to get the exact pre-install file. Remove the managed Vim link if overlay mode created it and you want to undo that part too. If an installation was interrupted, compare the active file with the backup before moving a stale backup aside and retrying. Open a new shell to verify recovery.

**Standalone:** To restore your pre-install configuration, check the targets with `readlink` and remove only the installer-created links to `~/.shell-setup/zshrc` and `~/.shell-setup/vimrc`. Use the same `ZDOTDIR` for `.zshrc` that you used during installation. Move your backups back to their original names. If restoring the previous installer, also put its installation directory back. Once the links are removed, you can move the managed directory aside. Start a new Zsh session and reopen Vim.

## Local customisation

Put your files in `${XDG_CONFIG_HOME:-$HOME/.config}/shell-setup`, or set an absolute `SHELL_SETUP_LOCAL_DIR` before startup.

- `before.zsh` runs after the project selects platform defaults. In standalone mode it runs before Oh My Zsh loads. In overlay mode the existing startup may already have loaded Oh My Zsh. The hook can customise the overlay theme and added plugins.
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
