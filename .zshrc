# theme
eval "$(starship init zsh)"

# zoxide
eval "$(zoxide init zsh)"

# keymaps
bindkey -e

# history
HISTFILE=~/.zsh_history
SAVEHIST=10000
HISTSIZE=10000
setopt SHARE_HISTORY
setopt HIST_IGNORE_ALL_DUPS
setopt HIST_IGNORE_SPACE
setopt EXTENDED_HISTORY
zshaddhistory() { whence ${${(z)1}[1]} >| /dev/null || return 1 }

# autostart
if [[ ... ]]; then
    fortune | cowsay -r | lolcat
fi

# alias
alias hyprc='nvim ~/.config/hypr/hyprland.conf'
alias zshc='nvim ~/.zshrc'
alias e='eza -F -a'
alias el='eza -F -a -l'
alias downloading='systemd-inhibit --what=sleep:handle-lid-switch --who="fish" --why="Downloading" --mode=block sleep infinity'

# 寂静启动 GUI 应用的包装函数
run() {
    "$@" > /dev/null 2>&1 &!
}

# yazi
function y() {
	local tmp="$(mktemp -t "yazi-cwd.XXXXXX")" cwd
	command yazi "$@" --cwd-file="$tmp"
	IFS= read -r -d '' cwd < "$tmp"
	[ "$cwd" != "$PWD" ] && [ -d "$cwd" ] && builtin cd -- "$cwd"
	command rm -f -- "$tmp"
}

# plugins
source <(fzf --zsh)
source /usr/share/zsh/plugins/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh
source /usr/share/zsh/plugins/zsh-autosuggestions/zsh-autosuggestions.zsh
source ~/.zsh/catppuccin_macchiato-zsh-syntax-highlighting.zsh
zstyle ':completion:*' menu select
autoload -Uz compinit
compinit


# secrets
source ~/.secrets

# >>> conda initialize >>>
# !! Contents within this block are managed by 'conda init' !!
# __conda_setup="$('/opt/miniforge/bin/conda' 'shell.zsh' 'hook' 2> /dev/null)"
# if [ $? -eq 0 ]; then
#     eval "$__conda_setup"
# else
#     if [ -f "/opt/miniforge/etc/profile.d/conda.sh" ]; then
#         . "/opt/miniforge/etc/profile.d/conda.sh"
#     else
#         export PATH="/opt/miniforge/bin:$PATH"
#     fi
# fi
# unset __conda_setup
# <<< conda initialize <<<

export MAMBA_ROOT_PREFIX=/opt/miniforge
mamba() {
  unfunction mamba
  eval "$(/opt/miniforge/bin/mamba shell hook --shell zsh)"
  mamba "$@"
}
