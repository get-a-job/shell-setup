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
    cp -R "$project/install.sh" "$project/config" "$project/tests" "$stage/"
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
mkdir "$HOME"
cd "$HOME"
installer="$project/install.sh"
destination="$HOME/.shell-setup"

run bash -n "$installer"
run bash -n "$project/tests/run.sh"
for file in "$project/config/zshrc" "$project/config/cobalt2.zsh-theme" "$project"/config/platform/*.zsh; do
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
