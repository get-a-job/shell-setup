#!/usr/bin/env bash
set -euo pipefail

project=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)
if [[ $EUID -eq 0 && $(uname -s) == Linux ]]; then
    if ! command -v runuser >/dev/null || ! id -u nobody >/dev/null 2>&1 || [[ $(id -u nobody) == 0 ]]; then
        printf '%s\n' 'FAIL: root-run Linux tests require runuser and the unprivileged nobody account' >&2
        exit 1
    fi

    # The container checkout may be under a directory only root can traverse.
    stage=$(mktemp -d /tmp/shell-setup-tests.XXXXXXXX)
    trap 'rm -rf -- "$stage"' EXIT
    cp -R "$project/install.sh" "$project/install-overlay.sh" "$project/config" "$project/tests" "$stage/"
    chmod -R a+rX "$stage"
    cd "$stage"
    runuser -u nobody -- env TMPDIR=/tmp bash tests/run.sh
    exit
fi

tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
log="$tmp/output"
fail() {
    printf 'FAIL: %s\n' "$*" >&2
    if [[ -s $log ]]; then
        printf '%s\n' 'Last captured command output:' >&2
        cat "$log" >&2
    fi
    exit 1
}
trap 'fail "line $LINENO: $BASH_COMMAND (exit $?)"' ERR

run() {
    local result=0
    "$@" > "$log" 2>&1 || result=$?
    (( result == 0 )) || fail "$* (exit $result)"
}

check_startup() {
    local result=0
    zsh -ic "$1" > "$log" 2>&1 || result=$?
    if (( result != 0 )) || [[ -s $log ]]; then
        printf '%s\n' 'System Zsh completion audit (without startup files):' >&2
        zsh --version >&2
        zsh -fc '
            autoload -Uz compaudit
            if insecure=$(compaudit); then
                print "No insecure directories or files in the default completion path."
            else
                for entry in "${(@f)insecure}"; do
                    [[ -z $entry ]] || ls -ld -- "$entry"
                done
            fi
        ' >&2 || printf '%s\n' 'Could not complete the system completion audit.' >&2
        fail "interactive Zsh startup failed or wrote unexpected output (exit $result)"
    fi
}

reject() {
    local message=$1
    shift
    if "$@" > "$log" 2>&1; then fail "unexpected success: $*"; fi
    grep -Fq -- "$message" "$log" || fail "expected diagnostic: $message"
}

unset ZDOTDIR XDG_CONFIG_HOME SHELL_SETUP_LOCAL_DIR ZSH ZSH_CUSTOM DEFAULT_USER SHELL_SETUP_APP_SENTINEL
export HOME="$tmp/home with spaces" TERM=xterm-256color
# Minimal Ubuntu containers can default to the C locale, which cannot render prompt glyphs.
if [[ $(uname -s) == Linux ]]; then
    export LC_ALL=C.UTF-8
fi
mkdir "$HOME"
cd "$HOME"
installer="$project/install.sh"
destination="$HOME/.shell-setup"

run bash -n "$installer"
run bash -n "$project/tests/run.sh"
for file in "$project/config/zshrc" "$project/config/"*.zsh "$project/config/cobalt2.zsh-theme" "$project"/config/platform/*.zsh; do
    run zsh -fn "$file"
done
run zsh -fc 'source "$1"; [[ $ZSH_THEME == agnoster && ${#plugins} == 0 ]]' _ "$project/config/platform/ubuntu.zsh"
run zsh -fc 'source "$1"; [[ $ZSH_THEME == cobalt2 && ${plugins[*]} == macos ]]' _ "$project/config/platform/macos.zsh"
printf '%s\n' 'PASS: syntax and both platform fragments'

printf 'existing\n' > "$HOME/.zshrc"
ln -s "$tmp/missing" "$HOME/.vimrc"
reject "existing configuration: $HOME/.zshrc" "$installer"
grep -Fq "existing configuration: $HOME/.vimrc" "$log" || fail 'missing Vim conflict diagnostic'
[[ $(cat "$HOME/.zshrc") == existing && $(readlink "$HOME/.vimrc") == "$tmp/missing" ]]
[[ ! -e $destination ]]
mv "$HOME/.zshrc" "$HOME/.zshrc.backup"
mv "$HOME/.vimrc" "$HOME/.vimrc.backup"

mkdir "$destination"
printf 'keep\n' > "$destination/personal"
reject 'existing unmanaged installation directory' "$installer"
[[ $(cat "$destination/personal") == keep ]]
mv "$destination" "$HOME/unmanaged-backup"
printf '%s\n' 'PASS: unmanaged files, dangling symlinks and directories are preserved'

run "$installer"
plugin="$destination/custom/plugins/zsh-autosuggestions/zsh-autosuggestions.zsh"
mv "$plugin" "$tmp/plugin"
reject "incomplete dependency: missing or unreadable $plugin" "$installer"
[[ ! -e $plugin ]]
mv "$tmp/plugin" "$plugin"
plugin_head=$(git -C "${plugin%/*}" rev-parse HEAD)
run "$installer"
[[ $(git -C "${plugin%/*}" rev-parse HEAD) == "$plugin_head" ]]
[[ $(readlink "$HOME/.zshrc") == "$destination/zshrc" && $(readlink "$HOME/.vimrc") == "$destination/vimrc" ]]

mkdir "$tmp/transferred"
cp -R "$project/config" "$installer" "$tmp/transferred/"
printf '\n# Test a changed payload\n' >> "$tmp/transferred/config/zshrc"
run "$tmp/transferred/install.sh"
grep -Fq '# Test a changed payload' "$HOME/.zshrc" || fail 'transferred install did not update the configuration'
[[ $(readlink "$HOME/.zshrc") == "$destination/zshrc" ]]
printf '%s\n' 'PASS: first install, dependency validation, repeat install and transferred update'

mkdir -p "$HOME/.config/shell-setup"
printf 'typeset before_hook=loaded\n' > "$HOME/.config/shell-setup/before.zsh"
printf 'typeset after_hook=loaded\n' > "$HOME/.config/shell-setup/after.zsh"
printf 'export SHELL_SETUP_APP_SENTINEL=loaded\n' > "$HOME/.env"
printf 'existing tmux config\n' > "$HOME/.tmux.conf"

check_startup '
  fail() { print -u2 -- "$*"; exit 1; }
  [[ $before_hook == loaded && $after_hook == loaded && -z $SHELL_SETUP_APP_SENTINEL ]] ||
    fail "local hook or application environment assertion failed"
  zstyle -a ":completion:*" matcher-list matchers
  [[ ( -o correct || -o correct_all ) && "${matchers[*]}" == *"-_"* ]] ||
    fail "correction or hyphen-insensitive completion missing"
  (( $+functions[compdef] && $+functions[_zsh_autosuggest_start] && $+functions[_zsh_highlight] )) ||
    fail "completion, autosuggestions or highlighting missing"
  (( $+functions[prompt_git] && $+aliases[gst] )) || fail "Git prompt or aliases missing"
  expected=(colored-man-pages git)
  case $OSTYPE in
    darwin*) theme=cobalt2; expected+=(macos) ;;
    linux*) theme=agnoster ;;
  esac
  expected+=(zsh-autosuggestions zsh-syntax-highlighting)
  [[ $ZSH_THEME == "$theme" && "${plugins[*]}" == "${expected[*]}" ]] ||
    fail "unexpected theme or plugins: $ZSH_THEME / ${plugins[*]}"
  [[ $(prompt_context) == *"%n@%m"* ]] || fail "hostname missing from prompt context"
'

printf 'let g:shell_setup_hook_loaded = 1\n' > "$HOME/.config/shell-setup/after.vim"
run vim -n -es -i NONE -V1 -u "$HOME/.vimrc" \
    '+if ! &number || &tabstop != 4 || &shiftwidth != 4 || &softtabstop != 4 || ! &expandtab || ! exists("g:syntax_on") || ! exists("g:shell_setup_hook_loaded") | echom "Unexpected Vim defaults or missing local hook" | cquit | endif' \
    '+qa!'
printf '%s\n' 'PASS: interactive Zsh, exact plugin list, Vim and local hooks'
run python3 "$project/tests/git-prompt-pty.py"
cat "$log"

rm "$HOME/.zshrc" "$HOME/.vimrc"
mv "$HOME/.zshrc.backup" "$HOME/.zshrc"
mv "$HOME/.vimrc.backup" "$HOME/.vimrc"
[[ $(cat "$HOME/.zshrc") == existing && $(readlink "$HOME/.vimrc") == "$tmp/missing" ]]
[[ -f $HOME/.config/shell-setup/after.zsh && -f $HOME/.env ]]
[[ $(cat "$HOME/.tmux.conf") == 'existing tmux config' ]]

mv "$HOME/.vimrc" "$HOME/.vimrc.backup"
export ZDOTDIR="$HOME/zsh config"
mkdir "$ZDOTDIR"
run "$installer"
[[ $(cat "$HOME/.zshrc") == existing && -L $ZDOTDIR/.zshrc ]]
check_startup '[[ $after_hook == loaded ]]'
run zsh -c '[[ -z $after_hook && -z $SHELL_SETUP_APP_SENTINEL ]]'
printf '%s\n' 'PASS: restoration, configuration boundaries, ZDOTDIR and non-interactive startup'

# Keep real upstream checkouts, but use a separate home for the overlay scenarios.
standalone="$destination"
unset ZDOTDIR
export HOME="$tmp/overlay home"
mkdir "$HOME"
cd "$HOME"

# A fresh overlay creates a regular entry point and leaves normal history saving on.
run bash "$project/install-overlay.sh"
[[ -f $HOME/.zshrc && ! -L $HOME/.zshrc && -L $HOME/.vimrc ]]
[[ ! -e $HOME/.zshrc.before-shell-setup-overlay ]]
check_startup '
  [[ -o hist_save_by_copy && -o correct_all ]] &&
  (( $+functions[omz] && $+functions[_zsh_highlight] && $+aliases[gst] ))
'
printf '%s\n' 'PASS: fresh overlay'

export HOME="$tmp/preconfigured home"
mkdir -p "$HOME/toolchain/bin"
cd "$HOME"
mv "$standalone/oh-my-zsh" "$HOME/.oh-my-zsh"
mkdir "$HOME/custom-omz"
printf '(( ++omz_startups ))\n' > "$HOME/custom-omz/counter.zsh"
printf '#!/bin/sh\nprintf "development-tool\\n"\n' > "$HOME/toolchain/bin/development-tool"
chmod +x "$HOME/toolchain/bin/development-tool"
cat > "$HOME/sdk-init.zsh" <<'ZSH'
sdk() { print -r -- sdk-ready; }
ZSH
cat > "$HOME/node-init.zsh" <<'ZSH'
nvm() { print -r -- nvm-ready; }
ZSH
cat > "$HOME/.zshrc" <<'ZSH'
export PATH="$HOME/toolchain/bin:$PATH"
source "$HOME/sdk-init.zsh"
export ZSH="$HOME/.oh-my-zsh"
export ZSH_CUSTOM="$HOME/custom-omz"
ZSH_THEME=robbyrussell
plugins=()
zstyle ':omz:update' mode disabled
source "$ZSH/oh-my-zsh.sh"
source "$HOME/node-init.zsh"
alias local_hook='print local-ready'
alias gst='print custom-status'
HISTFILE="$HOME/project-history"
ZSH
printf '%s\n' 'unmanaged Vim settings' > "$HOME/.vimrc"
printf '%s\n' ': 1:0;history sentinel' > "$HOME/project-history"
cp "$HOME/.zshrc" "$tmp/original-zshrc"
cp "$HOME/project-history" "$tmp/original-history"
run bash "$project/install-overlay.sh"
cmp "$tmp/original-zshrc" "$HOME/.zshrc.before-shell-setup-overlay"
cmp "$tmp/original-history" "$HOME/project-history"
cp "$HOME/.zshrc" "$tmp/overlaid-zshrc"
run "$installer" --overlay
cmp "$tmp/overlaid-zshrc" "$HOME/.zshrc"
[[ ! -e $HOME/.shell-setup/oh-my-zsh && $(cat "$HOME/.vimrc") == 'unmanaged Vim settings' ]]
check_startup '
  [[ $omz_startups == 1 && $ZSH_CUSTOM == "$HOME/custom-omz" ]] || { print -u2 "Oh My Zsh or its custom startup changed"; exit 1; }
  [[ $(sdk) == sdk-ready && $(nvm) == nvm-ready && $(development-tool) == development-tool ]] ||
    { print -u2 "development tooling missing"; exit 1; }
  [[ $aliases[local_hook] == "print local-ready" && $aliases[gst] == "print custom-status" ]] ||
    { print -u2 "custom aliases changed"; exit 1; }
  expected=agnoster
  [[ $OSTYPE != darwin* ]] || expected=cobalt2
  zstyle -a ":completion:*" matcher-list matchers
  [[ $ZSH_THEME == "$expected" && -o correct_all && -o hist_save_by_copy &&
     "${matchers[*]}" == *"-_"* && $HISTFILE == "$HOME/project-history" ]] ||
    { print -u2 "overlay preferences or history incorrect"; exit 1; }
  (( $+functions[prompt_git] && $+aliases[gds] && $+functions[man] &&
     $+functions[_zsh_autosuggest_start] && $+functions[_zsh_highlight] ))
'
run python3 "$project/tests/git-prompt-pty.py" --smoke
cat "$log"
mv "$HOME/.zshrc.before-shell-setup-overlay" "$HOME/.zshrc"
cmp "$tmp/original-zshrc" "$HOME/.zshrc"
check_startup '[[ $ZSH_THEME == robbyrussell && $omz_startups == 1 && $(development-tool) == development-tool ]]'
printf '%s\n' 'PASS: overlay preserves toolchain, Oh My Zsh, aliases and history; backup restores original startup'
