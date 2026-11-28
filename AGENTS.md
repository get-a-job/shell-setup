# Working in this repository

- Preserve the interactive behaviour in [desired state](docs/desired-state.md) before changing implementation. Keep Bash compatible with the system Bash on macOS.
- Keep shared settings in `config/zshrc`, platform differences in `config/platform/`, and machine settings in external hooks.
- When changing plugins, themes, or user-facing shell functionality, review [the tutorial](tutorial/index.html) and update affected explanations and examples. Distinguish configured features from tools installed separately.
- Keep provisioning, application and infrastructure environments, runtime setup, credentials, terminal client profiles, tmux and Powerline outside this project.
- Use isolated home directories for automated tests. Never run a provisioning script or target live infrastructure to verify a change.
- Record executed and outstanding checks in [verification](docs/testing.md). Keep existing user files intact and report conflicts.
