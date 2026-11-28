# VS Code Dev Containers

Use VS Code's built-in dotfiles integration to apply this setup when a dev container is created. Keep the private repository URL in your **local User Settings**. Application repositories only need to provide a suitable Linux image and non-root user. This guide uses an Ubuntu 26.04 container and local Docker. [VS Code dotfiles integration](https://code.visualstudio.com/docs/devcontainers/containers#_personalizing-with-dotfile-repositories)

## Configure VS Code and SSH

On the host, open **Preferences: Open User Settings (JSON)** and merge these settings:

```json
{
  "dotfiles.repository": "ssh://git@github.com/get-a-job/shell-setup.git",
  "dotfiles.targetPath": "~/.shell-setup-source",
  "dotfiles.installCommand": "install-overlay.sh"
}
```

The target path is the repository checkout in the container user's home. The installer separately creates `~/.shell-setup` for the deployed configuration and public dependencies. Keep the two paths distinct. The overlay entry point runs without prompting, preserves the container’s existing startup and backs up a regular `.zshrc`. Use `install.sh` in User Settings if you prefer standalone mode and the container lacks unmanaged shell entry points. [Installation modes and recovery](install-and-deploy.md#installation-modes)

1. On the host, use `ssh-add -l` to check that the SSH agent has an identity authorised for the private repository. If needed, start or unlock your host agent and load the key there with `ssh-add /path/to/your/private-key`. Confirm repository access with `git ls-remote ssh://git@github.com/get-a-job/shell-setup.git HEAD`.
2. Open or restart VS Code with access to that host agent. Dev Containers forwards the agent when available. The container uses the forwarded socket to request signatures. Keep private keys on the host, and only open trusted containers with your agent available.
3. GitHub's SSH host key must also be trusted in the environment doing the clone. For unattended setup, provision the verified public GitHub host key in the container's `/etc/ssh/ssh_known_hosts` or the target user's `~/.ssh/known_hosts` if it is absent. Verify against GitHub's published fingerprint before accepting a prompt or adding an entry.
4. If automatic cloning fails, use **Dev Containers: Show Container Log** to distinguish host-key verification, agent availability, and repository permission errors. From an attached terminal, check `ssh-add -l` and repeat the `git ls-remote` command. A successful terminal check alone does not establish that the agent was available during the initial dotfiles clone. If the clone still fails during setup, use the local checkout method below.

[VS Code credential and SSH agent forwarding](https://code.visualstudio.com/remote/advancedcontainers/sharing-git-credentials) · [GitHub SSH host fingerprints](https://docs.github.com/en/authentication/keeping-your-account-and-data-secure/githubs-ssh-key-fingerprints)

## Container requirements

Provide Bash, Git, Zsh, Vim, and Python 3 before the dotfiles command runs. On Ubuntu, add `openssh-client` for the private SSH clone and `ca-certificates` for the installer's HTTPS clones of Oh My Zsh and its two plugins. Include `man-db` and `less` to use the coloured man-page feature. Install packages in the image or via existing provisioning, then run the installer as the intended user with a writable home. The installer rejects UID 0. Use the image's existing non-root user through `remoteUser` if needed. [VS Code non-root users](https://code.visualstudio.com/remote/advancedcontainers/add-nonroot-user)

### Minimal disposable example

If your existing Dev Container already meets these requirements, use the User Settings above on their own. To try the integration independently, create these two files in a disposable workspace.

`.devcontainer/Dockerfile`

```dockerfile
FROM ubuntu:26.04
RUN apt-get update \
    && apt-get install -y --no-install-recommends bash ca-certificates git openssh-client zsh vim python3 man-db less \
    && rm -rf /var/lib/apt/lists/*
RUN useradd --create-home --shell /bin/bash vscode
```

`.devcontainer/devcontainer.json`

```json
{
  "name": "Shell setup test",
  "build": { "dockerfile": "Dockerfile" },
  "remoteUser": "vscode"
}
```

Provide GitHub host trust for the test image as described above, then use **Dev Containers: Reopen in Container**. [Create a Dev Container](https://code.visualstudio.com/docs/devcontainers/create-dev-container)

## Conflicts and terminal settings

The overlay keeps an existing regular `.zshrc` and preserves an existing `.vimrc`. It reports conflicts for symlinked or non-regular `.zshrc` entries and an unmanaged `~/.shell-setup` directory. Review the [conflict and recovery instructions](install-and-deploy.md#installation-modes) before moving files. If a custom `ZDOTDIR` is in use, export it before retrying. When a history file is individually bind-mounted, the overlay uses in-place writes if Linux's `mountpoint` command is available.

Once attached, use **Terminal: Select Default Profile** and choose **zsh** for the container, then open a new terminal. In the container's Remote Settings you can alternatively set `"terminal.integrated.defaultProfile.linux": "zsh"` if that profile is available. This leaves the account's login shell alone. A Linux container uses Agnoster even when VS Code runs on macOS. [VS Code terminal profiles](https://code.visualstudio.com/docs/terminal/profiles)

Install a font with Powerline-compatible glyphs on the machine running the VS Code UI and set `terminal.integrated.fontFamily` to its installed family name in local User Settings. The UI renders the prompt, so the container image can stay as it is. [VS Code terminal appearance](https://code.visualstudio.com/docs/terminal/appearance)

## Rebuild and update

Use **Dev Containers: Rebuild Container** after changing image packages or the container user. A fresh container with an unpersisted home gets a fresh dotfiles install. A persisted home can retain both the checkout and deployed files. Back up any container-only data you need before rebuilding.

For an existing checkout on the intended branch, update and redeploy explicitly:

```sh
git -C "$HOME/.shell-setup-source" pull --ff-only
bash "$HOME/.shell-setup-source/install-overlay.sh"
```

Open a new terminal after redeploying. The installer reuses its public dependency checkouts and replaces the managed configuration files. Put per-container overrides in the [local hooks](install-and-deploy.md#local-customisation). [VS Code rebuild behaviour](https://code.visualstudio.com/docs/devcontainers/create-dev-container)

## Alternative using a local checkout

For a container where automatic private cloning is unavailable, use a checkout already on the host. For local Docker, you can bind-mount just that checkout read-only using a local Dev Container override or a disposable configuration:

```json
{
  "mounts": [
    "source=${localEnv:HOME}/repos/get-a-job-github/shell-setup,target=/mnt/shell-setup,type=bind,readonly"
  ]
}
```

Adjust the host path as needed. Rebuild to add the mount, then run `bash /mnt/shell-setup/install-overlay.sh` in the container as the non-root user. The installer reads from the mount and writes to the container user's home. You can also transfer an exported checkout into the container and run its installer there. Either way, the initial install still needs HTTPS access to the public dependency repositories. [VS Code local file mounts](https://code.visualstudio.com/remote/advancedcontainers/add-local-file-mount)

## Verification

**Verified against this repository:** The installer rejects root, detects conflicting dotfiles, reads configuration relative to its own path, and deploys to the target user's home. Linux selects Agnoster. The [existing test suite](testing.md) covers conflicts, repeat installation, and interactive startup in isolated homes.

**Awaiting Dev Containers verification:** The private SSH clone during automatic dotfiles setup, the disposable image example, Remote Settings, host glyph rendering, and rebuild behaviour have not been tested end to end.

- [ ] On the host and inside the container, check that the agent lists a key and that `git ls-remote` can read the private repository.
- [ ] Open a fresh container and check the creation log for the dotfiles clone and successful installer exit. In its terminal, run `id -u` and confirm it is nonzero. Check that `HOME` is writable and that the marked overlay line appears once in `${ZDOTDIR:-$HOME}/.zshrc`. Confirm pre-existing tools and custom hooks still work.
- [ ] Open a new integrated Zsh terminal. Check `print -r -- "$ZSH_THEME"` for `agnoster`, check the prompt glyphs and Git status, then try completion, an autosuggestion and Vim.
- [ ] In a disposable home, confirm an existing regular `.zshrc` is backed up and that deleting the marked line restores ordinary startup. Test the manual local-checkout method if automatic cloning is unavailable.
- [ ] Rebuild a fresh test container and repeat the startup checks. If you persist the home, test pulling and redeploying from the preserved checkout.
