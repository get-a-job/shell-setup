#!/usr/bin/env bash
set -euo pipefail

die() { printf 'shell-setup: %s\n' "$*" >&2; exit 1; }
overlay=false
if [[ ${1:-} == --overlay ]]; then
    overlay=true
    shift
fi
[[ $# -eq 0 ]] || die 'usage: ./install.sh [--overlay]'
[[ $EUID -ne 0 ]] || die 'run as the target user, without sudo'
[[ ${HOME:-} = /* && -d "$HOME" ]] || die 'HOME must be an existing absolute directory'
dotdir=${ZDOTDIR:-$HOME}
[[ $dotdir = /* && -d $dotdir ]] || die 'ZDOTDIR must be an existing absolute directory'

case $(uname -s) in
    Darwin) required_plugins=(colored-man-pages git macos) ;;
    Linux) required_plugins=(colored-man-pages git) ;;
    *) die 'supported platforms are macOS and Ubuntu' ;;
esac

source_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)/config
destination="$HOME/.shell-setup"
ohmyzsh="$destination/oh-my-zsh"
custom="$destination/custom"
zshrc="$dotdir/.zshrc"
vimrc="$HOME/.vimrc"

check_dotfile() {
    local path=$1 target=$2
    if [[ ! -e $path && ! -L $path ]] || [[ -L $path && $(readlink "$path") == "$target" ]]; then
        return 0
    fi
    printf 'shell-setup: existing configuration: %s\n' "$path" >&2
    return 1
}

overlay_line='source "$HOME/.shell-setup/overlay.zsh" # shell-setup overlay'
backup="$zshrc.before-shell-setup-overlay"
already_installed=false
if $overlay; then
    if [[ -L $zshrc || ( -e $zshrc && ! -f $zshrc ) ]]; then
        die "overlay requires a regular file or absent .zshrc: $zshrc"
    elif [[ -f $zshrc ]] && grep -Fxq "$overlay_line" "$zshrc"; then
        already_installed=true
    elif [[ -e $backup || -L $backup ]]; then
        die "overlay backup already exists: $backup; move it aside before retrying"
    fi
else
    conflict=0
    check_dotfile "$zshrc" "$destination/zshrc" || conflict=1
    check_dotfile "$vimrc" "$destination/vimrc" || conflict=1
    (( conflict == 0 )) || die 'move conflicting files to unused backup names and retry'
fi

for cmd in git zsh vim python3; do
    command -v "$cmd" >/dev/null || die "missing prerequisite: $cmd"
done
for file in zshrc overlay.zsh preferences.zsh git-prompt.zsh platform/macos.zsh platform/ubuntu.zsh cobalt2.zsh-theme; do
    [[ -r $source_dir/$file ]] || die "missing configuration: $source_dir/$file"
    zsh -fn "$source_dir/$file" || die "invalid Zsh syntax: $source_dir/$file"
done
[[ -r $source_dir/git-prompt.py ]] || die "missing configuration: $source_dir/git-prompt.py"
[[ -r $source_dir/vimrc ]] || die "missing configuration: $source_dir/vimrc"

umask 077
if [[ ! -e $destination && ! -L $destination ]]; then
    mkdir "$destination"
    touch "$destination/.managed"
fi
[[ -d $destination && ! -L $destination && -f $destination/.managed ]] ||
    die "existing unmanaged installation directory: $destination"

clone_if_missing() {
    local repository=$1 path=$2
    if [[ ! -e $path && ! -L $path ]]; then
        GIT_TERMINAL_PROMPT=0 git clone --depth 1 "https://github.com/$repository.git" "$path" ||
            die "could not clone $repository into $path"
    fi
}

require_file() {
    [[ -f $1 && -r $1 ]] || die "incomplete dependency: missing or unreadable $1"
}

if $overlay && [[ -r "$HOME/.oh-my-zsh/oh-my-zsh.sh" ]]; then
    ohmyzsh="$HOME/.oh-my-zsh"
else
    clone_if_missing ohmyzsh/ohmyzsh "$ohmyzsh"
fi
require_file "$ohmyzsh/oh-my-zsh.sh"
require_file "$ohmyzsh/themes/agnoster.zsh-theme"
for plugin in "${required_plugins[@]}"; do
    require_file "$ohmyzsh/plugins/$plugin/$plugin.plugin.zsh"
done

mkdir -p "$custom/plugins" "$custom/themes" "$destination/platform"
for plugin in zsh-autosuggestions zsh-syntax-highlighting; do
    clone_if_missing "zsh-users/$plugin" "$custom/plugins/$plugin"
    require_file "$custom/plugins/$plugin/$plugin.plugin.zsh"
    require_file "$custom/plugins/$plugin/$plugin.zsh"
done

cp "$source_dir/"{zshrc,overlay.zsh,preferences.zsh,git-prompt.zsh,git-prompt.py,vimrc} "$destination/"
cp "$source_dir/platform/"*.zsh "$destination/platform/"
cp "$source_dir/cobalt2.zsh-theme" "$custom/themes/"

if $overlay; then
    if ! $already_installed; then
        staged=$(mktemp "$dotdir/.shell-setup-overlay.XXXXXXXX")
        trap 'rm -f -- "$staged"' EXIT
        if [[ -f $zshrc ]]; then
            cp -p "$zshrc" "$staged"
        fi
        printf '\n%s\n' "$overlay_line" >> "$staged"
        zsh -fn "$staged" || die "cannot append the overlay safely: $zshrc"
        if [[ -f $zshrc ]]; then
            # Never overwrite a backup, including one made during this run.
            (set -o noclobber; cat "$zshrc" > "$backup") || die "cannot back up $zshrc"
            cp -p "$zshrc" "$backup"
        fi
        mv -f "$staged" "$zshrc"
    fi
else
    [[ -L $zshrc ]] || ln -s "$destination/zshrc" "$zshrc"
fi
[[ -e $vimrc || -L $vimrc ]] || ln -s "$destination/vimrc" "$vimrc"
printf 'Installed shell configuration in %s. Start a new Zsh session to load it.\n' "$destination"
