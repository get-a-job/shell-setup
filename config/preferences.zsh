plugins+=(colored-man-pages git)
case $OSTYPE in
  darwin*) source "$_shell_setup_dir/platform/macos.zsh" ;;
  linux*) source "$_shell_setup_dir/platform/ubuntu.zsh" ;;
  *) print -u2 'shell-setup: unsupported platform'; return 1 ;;
esac
plugins+=(zsh-autosuggestions zsh-syntax-highlighting)
