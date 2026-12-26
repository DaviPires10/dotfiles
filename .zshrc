# If you come from bash you might have to change your $PATH.
export PATH=$HOME/bin:/usr/local/bin:$HOME/.local/share/bin:$PATH

export ZSH="/usr/share/oh-my-zsh"

ZSH_THEME="eastwood" # set by `omz`

plugins=(
	archlinux
	zoxide
	sudo
	extract
	eza
)

source <(fzf --zsh)
source $ZSH/oh-my-zsh.sh
source /usr/share/zsh/plugins/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh
source /usr/share/zsh/plugins/zsh-autosuggestions/zsh-autosuggestions.zsh

function y() {
	local tmp="$(mktemp -t "yazi-cwd.XXXXXX")" cwd
	yazi "$@" --cwd-file="$tmp"
	IFS= read -r -d '' cwd < "$tmp"
	[ -n "$cwd" ] && [ "$cwd" != "$PWD" ] && builtin cd -- "$cwd"
	rm -f -- "$tmp"
}

# Set-up FZF key bindings (CTRL R for fuzzy history finder)

HISTFILE=~/.zsh_history
setopt appendhistory

# Aliases
alias ytm='/bin/yt-dlp -x --audio-format mp3 --add-metadata --embed-thumbnail -o "%(title)s.%(ext)s"'
alias yt-dlp='/bin/yt-dlp -o "%(title)s.%(ext)s"'

alias cd..='z ..'
alias grep='rg'
alias find='fd'
alias mv='mv -iv'
alias cp='cp -riv'
alias mkdir='mkdir -vp'
alias ssh='kitten ssh'

alias bc='calc'
alias lsusb='cyme'
alias fkill='ps -e | fzf | awk "{print $1}" | xargs kill'

alias proton='WINEPREFIX=$HOME/.proton STEAM_COMPAT_DATA_PATH=$WINEPREFIX wine'

if [[ "$TERM_PROGRAM" == "zed" ]]; then
  export EDITOR=zeditor
fi
