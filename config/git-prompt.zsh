# Only replace the Git segments of the two supported themes.
[[ $ZSH_THEME == (agnoster|cobalt2) ]] || return 0

typeset -g _shell_setup_git_worker="$_shell_setup_dir/git-prompt.py"
typeset -g _shell_setup_git_theme=$ZSH_THEME
typeset -gi _shell_setup_git_epoch=0 _shell_setup_git_fd=-1 _shell_setup_git_request=0
typeset -gi _shell_setup_git_next=0
typeset -ga _shell_setup_git_result
autoload -Uz add-zsh-hook

_shell_setup_git_scan() {
  (( _shell_setup_git_fd == -1 && SECONDS >= _shell_setup_git_next )) || return 0
  [[ -o zle ]] && (( $+commands[python3] && $+commands[git] )) || return 0
  # One request per shell. The worker inherits the working directory.
  _shell_setup_git_request=$_shell_setup_git_epoch
  [[ ${_shell_setup_git_result[1]} != (clean|dirty) ]] || _shell_setup_git_result[1]=unknown
  exec {_shell_setup_git_fd}< <(
    exec "$commands[python3]" "$_shell_setup_git_worker" "$$" "$commands[git]" "${AGNOSTER_GIT_BRANCH_STATUS:-false}" 2>/dev/null
  )
  zle -F "$_shell_setup_git_fd" _shell_setup_git_ready
}

_shell_setup_git_close() {
  local fd=$_shell_setup_git_fd
  (( fd >= 0 )) || return 0
  zle -F "$fd"
  exec {fd}<&-
  _shell_setup_git_fd=-1
}

_shell_setup_git_ready() {
  local result
  # The worker writes one small record, after the Git commands finish.
  if [[ -z $2 || $2 == hup ]]; then
    IFS= read -r -u "$1" result
  fi
  _shell_setup_git_close
  if (( _shell_setup_git_request != _shell_setup_git_epoch )); then
    _shell_setup_git_scan
    return
  fi
  local separator=$'\x1f'
  _shell_setup_git_result=("${(@ps:$separator:)result}")
  if [[ ${_shell_setup_git_result[1]} != (none|clean|dirty|unknown) ]]; then
    _shell_setup_git_result=(unknown)
  fi
  _shell_setup_git_next=$(( SECONDS + 2 ))
  [[ ${_shell_setup_git_result[1]} != (unknown|none) ]] || _shell_setup_git_next=$(( SECONDS + 5 ))
  zle .reset-prompt
}

_shell_setup_git_chpwd() {
  (( ++_shell_setup_git_epoch ))
  _shell_setup_git_result=()
  _shell_setup_git_next=0
}

_shell_setup_git_preexec() {
  # Refresh immediately after a direct Git command, even inside the cache window.
  if [[ $2 == (git|command\ git)(\ *|) ]]; then
    _shell_setup_git_chpwd
  fi
}

add-zsh-hook preexec _shell_setup_git_preexec
add-zsh-hook precmd _shell_setup_git_scan
add-zsh-hook chpwd _shell_setup_git_chpwd
add-zsh-hook zshexit _shell_setup_git_close

if [[ $_shell_setup_git_theme == agnoster ]]; then
  # Upstream's optional inline directory layout also invokes Git synchronously.
  prompt_dir() { prompt_segment "${AGNOSTER_DIR_BG:-blue}" "${AGNOSTER_DIR_FG:-black}" '%~'; }
fi

prompt_git() {
  local state=${_shell_setup_git_result[1]} branch=${_shell_setup_git_result[2]}
  [[ -n $state && $state != none ]] || return 0
  branch=${branch//\%/%%}
  [[ ! -o promptbang ]] || branch=${branch//!/!!}
  local symbol=${_shell_setup_git_result[4]:-} marks=${_shell_setup_git_result[3]} bg fg
  case $state in
    unknown)
      bg=black fg=yellow marks='?'
      [[ -n $branch ]] || { symbol=Git; branch=; }
      ;;
    clean) bg=green fg=black ;;
    dirty) bg=yellow fg=black ;;
  esac
  if [[ $_shell_setup_git_theme == agnoster && $state != unknown ]]; then
    if [[ $state == clean ]]; then
      bg=${AGNOSTER_GIT_CLEAN_BG:-$bg} fg=${AGNOSTER_GIT_CLEAN_FG:-$fg}
    else
      bg=${AGNOSTER_GIT_DIRTY_BG:-$bg} fg=${AGNOSTER_GIT_DIRTY_FG:-$fg}
    fi
  fi
  [[ $_shell_setup_git_theme != cobalt2 || $state != dirty ]] || marks=±
  prompt_segment "$bg" "$fg" "$symbol${branch:+ $branch}${marks:+ $marks}"
}
