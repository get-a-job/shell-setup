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
