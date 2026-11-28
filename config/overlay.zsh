# Load at the end of the existing interactive startup file.
[[ -o interactive && -z ${_shell_setup_overlay_loaded:-} ]] || return 0
typeset -g _shell_setup_overlay_loaded=1
_shell_setup_dir=${${(%):-%N}:A:h}
_shell_setup_local=${SHELL_SETUP_LOCAL_DIR:-${XDG_CONFIG_HOME:-$HOME/.config}/shell-setup}

typeset -Ua plugins
_shell_setup_existing=("${plugins[@]}")
plugins=()
source "$_shell_setup_dir/preferences.zsh" || return 1
plugins=("${_shell_setup_existing[@]}" "${plugins[@]}")
[[ ! -r "$_shell_setup_local/before.zsh" ]] || source "$_shell_setup_local/before.zsh"
_shell_setup_theme=$ZSH_THEME
typeset -A _shell_setup_aliases
_shell_setup_aliases=("${(@kv)aliases}")

if (( ! $+functions[omz] )); then
  if [[ ! -r "${ZSH:-$HOME/.oh-my-zsh}/oh-my-zsh.sh" ]]; then
    ZSH="$_shell_setup_dir/oh-my-zsh"
    ZSH_CUSTOM=${ZSH_CUSTOM:-$_shell_setup_dir/custom}
  else
    ZSH=${ZSH:-$HOME/.oh-my-zsh}
  fi
  export ZSH
  if [[ ! -r "$ZSH/oh-my-zsh.sh" ]]; then
    print -u2 "shell-setup: missing Oh My Zsh at $ZSH; rerun the overlay installer"
    return 1
  fi
  # Let Oh My Zsh load the available plugins in its normal order. Managed
  # fallbacks are loaded below, without changing the existing custom directory.
  _shell_setup_wanted=("${plugins[@]}")
  plugins=()
  for _shell_setup_plugin in "${_shell_setup_wanted[@]}"; do
    if [[ -r "${ZSH_CUSTOM:-$ZSH/custom}/plugins/$_shell_setup_plugin/$_shell_setup_plugin.plugin.zsh" ||
          -r "$ZSH/plugins/$_shell_setup_plugin/$_shell_setup_plugin.plugin.zsh" ||
          -r "${ZSH_CUSTOM:-$ZSH/custom}/plugins/$_shell_setup_plugin/_$_shell_setup_plugin" ||
          -r "$ZSH/plugins/$_shell_setup_plugin/_$_shell_setup_plugin" ]]; then
      plugins+=("$_shell_setup_plugin")
    fi
  done
  ZSH_THEME=
  HYPHEN_INSENSITIVE=true
  ENABLE_CORRECTION=true
  zstyle ':omz:update' mode disabled
  source "$ZSH/oh-my-zsh.sh" || return 1
  _shell_setup_existing=("${plugins[@]}")
  plugins=("${_shell_setup_wanted[@]}")
fi

for _shell_setup_plugin in "${plugins[@]}"; do
  (( ${_shell_setup_existing[(Ie)$_shell_setup_plugin]} )) && continue
  case $_shell_setup_plugin in
    zsh-autosuggestions|zsh-syntax-highlighting)
      _shell_setup_plugin_dir="$_shell_setup_dir/custom/plugins/$_shell_setup_plugin" ;;
    colored-man-pages|git|macos)
      _shell_setup_plugin_dir="$ZSH/plugins/$_shell_setup_plugin" ;;
    *) continue ;;
  esac
  source "$_shell_setup_plugin_dir/$_shell_setup_plugin.plugin.zsh" || return 1
done

setopt correct_all
zstyle ':completion:*' matcher-list 'm:{[:lower:][:upper:]-_}={[:upper:][:lower:]_-}' 'r:|=*' 'l:|=* r:|=*'
ZSH_THEME=$_shell_setup_theme
case $ZSH_THEME in
  cobalt2) source "$_shell_setup_dir/custom/themes/cobalt2.zsh-theme" ;;
  agnoster) source "$ZSH/themes/agnoster.zsh-theme" ;;
  *)
    for _shell_setup_theme_dir in "$ZSH_CUSTOM" "$ZSH_CUSTOM/themes" "$ZSH/themes"; do
      [[ -n $ZSH_THEME && -r "$_shell_setup_theme_dir/$ZSH_THEME.zsh-theme" ]] || continue
      source "$_shell_setup_theme_dir/$ZSH_THEME.zsh-theme"
      break
    done ;;
esac

for _shell_setup_alias in "${(@k)_shell_setup_aliases}"; do
  aliases[$_shell_setup_alias]=${_shell_setup_aliases[$_shell_setup_alias]}
done
source "$_shell_setup_dir/git-prompt.zsh"
[[ ! -r "$_shell_setup_local/after.zsh" ]] || source "$_shell_setup_local/after.zsh"
# A bind-mounted file cannot be replaced by rename, but it can be rewritten.
if [[ $OSTYPE == linux* && -n ${HISTFILE:-} ]] && (( $+commands[mountpoint] )) && mountpoint -q -- "$HISTFILE"; then
  unsetopt hist_save_by_copy
fi
unset _shell_setup_dir _shell_setup_local _shell_setup_existing _shell_setup_theme \
      _shell_setup_wanted _shell_setup_plugin _shell_setup_plugin_dir _shell_setup_theme_dir _shell_setup_aliases _shell_setup_alias
