# Working in this repository

- Preserve the interactive behaviour in [desired state](docs/desired-state.md) before changing implementation. Keep Bash compatible with the system Bash on macOS.
- Keep shared settings in `config/zshrc`, platform differences in `config/platform/`, and machine settings in external hooks.
- Keep provisioning, application and infrastructure environments, runtime setup, credentials, terminal client profiles, tmux and Powerline outside this project.
- Use isolated home directories for automated tests. Never run a provisioning script or target live infrastructure to verify a change.
- Record executed and outstanding checks in [verification](docs/testing.md). Keep existing user files intact and report conflicts.
