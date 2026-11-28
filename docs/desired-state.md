# Desired state

A user opening a local terminal or an interactive SSH session gets a Zsh environment with the same conventions on macOS and Ubuntu. The prompt identifies the current working directory and host so the user can tell where commands will run. Within a Git working tree it shows the branch or detached state and indicates working-tree changes. Prompt colours and separators remain recognisable as Cobalt2 on macOS and Agnoster on Ubuntu.

Tab completes commands and paths and treats hyphens and underscores interchangeably. History-based autosuggestions help recall previous commands, and syntax highlighting gives feedback as a command is typed. Zsh offers spelling correction for mistyped commands. Man pages can display coloured headings and emphasis. Vim shows syntax, line numbers and four-space indentation with spaces. Platform conveniences remain available where relevant, including the macOS Finder helpers and the existing on-demand terminal utilities.

Users can adopt or remove the setup without losing personal files. A known project revision can be installed independently of either provisioning checkout. Interactive shells load only the project defaults and explicitly chosen user shell extensions. Host provisioning, services, infrastructure variables, application environments, runtime installations and selections, SSH identities, credentials, and terminal profiles, schemes and fonts are maintained externally. Any existing tmux or Powerline installation stays in place.

## Current implementation and differences

| Area | Implementation |
| --- | --- |
| Framework and shared plugins | Zsh and Oh My Zsh with `colored-man-pages`, `git`, autosuggestions and syntax highlighting, in that order relative to one another. Correction is now enabled on Ubuntu to meet the shared behaviour. |
| macOS | Cobalt2 from the installed copy identified by the macOS reference, with the existing cross symbol, colours and Git segments. The context segment now always includes user and short host. The `macos` plugin is retained. Optional general-purpose tools documented here are `tree`, `tldr` and `htop`. |
| Ubuntu | Oh My Zsh's Agnoster, which displays user and short host by default. `htop` and existing `neofetch` remain on-demand. Neofetch package availability on 26.04 remains unverified. |
| Vim | The two references carry identical active settings. The project keeps those settings in one file. |
| Installation | Package installation and login-shell changes happen separately. Standalone links are installed only in free locations or reused if already managed. Overlay mode preserves existing startup, uses the already-loaded Oh My Zsh session where available, and adds a reversible source line. The installer copies the supplied files into one installation directory. Git provides version selection and history. The three public dependency checkouts are cloned as needed and reused on repeat installs. |
| Terminal rendering | Theme glyphs are retained. The terminal client supplies a compatible font and the desired palette. The target receives no font, colour scheme, Powerline package or tmux configuration. |

## Reference evidence

- Ubuntu sibling `ubuntu-server-setup`, especially `docs/host-packages.md` (Personal shell and terminal settings), `docs/ubuntu-provisioning-design.md` (Personal configuration), and `uploads/setup-scripts/{zsh-setup.sh,dotfiles/.zshrc,dotfiles/.vimrc}`. The assessment identifies the plugin set, editor settings and environment coupling. The extraction follows the requested scope for tmux and Powerline.
- macOS reference was found at `~/repos/grey-shirt-github/mac-setup`. Its `terminal-setup.sh`, `cli-tool-installer.sh`, and `dotfiles/.zshrc` and `.vimrc` identify Cobalt2, the platform plugins, the terminal tools and the virtualenvwrapper, chruby and NVM settings. The actual prompt file came from the installed Oh My Zsh custom theme. [Cobalt2 upstream](https://github.com/wesbos/Cobalt2-iterm)
- The reference configuration also enabled `colorize` and the macOS configuration enabled `pip` and `python`. These plugins were removed from the extracted defaults.

## Git prompt behaviour

Agnoster's defaults run several Git commands and a `vcs_info` scan from prompt expansion. The original Cobalt2 segment also ran Git directly, including `parse_git_dirty`. The installed themes now render from a cached snapshot. Their ordinary directory, hostname, status and theme colours stay in place, and Git shows a branch or abbreviated detached commit plus dirty markers. Agnoster can still show ahead/behind arrows when `AGNOSTER_GIT_BRANCH_STATUS=true`. Its optional inline Git directory layout uses the ordinary full-directory segment instead. The Git segment does not show exact-match tags or in-progress operation labels.

The first prompt can appear before the Git segment. The status command has a two-second budget, with separate half-second budgets for the visibility check and optional fallback lookup. A failed or timed-out check shows `?`, with the branch if a separate bounded lookup can recover it. A normal directory and `oh-my-zsh.hide-status=1` omit the segment. Changing directories discards the previous result immediately. A shell keeps at most one Git worker active. The next prompt can refresh a successful result after two seconds, or a failed or absent result after five seconds. A direct Git command or directory change requests a fresh snapshot. Git configuration is read only, with command-scoped settings used to avoid optional locks and filesystem monitors. If the OS cannot stop a Git process immediately, the worker keeps its slot occupied and the terminal remains usable.

Oh My Zsh's async Git helpers do not intercept the direct calls in these themes, and its async registration API is internal. A Zsh async library could handle scheduling, but would still need Git timeouts and result validation. A Git-status daemon would add a native service and its own lifecycle. The project uses Zsh's line-editor file-descriptor callback and one short-lived Python 3 worker instead, including when overlay mode reuses an existing Oh My Zsh checkout. [Oh My Zsh async handlers](https://github.com/ohmyzsh/ohmyzsh/blob/master/lib/async_prompt.zsh) · [zsh-async](https://github.com/mafredri/zsh-async) · [Powerlevel10k's Git status backend](https://github.com/romkatv/powerlevel10k/tree/master/gitstatus)
