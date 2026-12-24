#  _        _
# | | _____| |__  _ __ ___
# | |/ / __| '_ \| '__/ __|
# |   <\__ \ | | | | | (__
# |_|\_\___/_| |_|_|  \___|
#
# ksh version of ~/.bashrc for OpenBSD ksh, oksh and ksh93
# ksh reads it through $ENV: export ENV=$HOME/.kshrc in ~/.profile, or
# ENV=$HOME/.kshrc oksh

case $- in
*i*) ;;
*) return 0 ;;
esac

# import files (shared with bash)
. ~/.config/alias/alias.sh
. ~/.config/alias/icons.sh

# add paths
case :$PATH: in
*:$HOME/.local/bin:*) ;;
*) PATH=$HOME/.local/bin:$PATH:$HOME/.cargo/bin ;;
esac

if [ "$(uname)" = OpenBSD ]; then
	case :$PATH: in
	*:$HOME/.local/bin/openbsd:*) ;;
	*) PATH=$HOME/.local/bin/openbsd:$PATH ;;
	esac

	# the gnu tools have a g in front of their name here
	alias grep='ggrep --color=auto'
	alias ls='gls --group-directories-first --color=auto'

	# aliases that mean something else on OpenBSD
	alias bsinstall='doas pkg_add'
	alias bssearch='pkg_info -Q'
	alias bsremove='doas pkg_delete'
	alias simg='feh'
	alias wm='$EDITOR $HOME/.config/bspwm/bspwmrc'
	alias mmrc='cd $HOME/.config/bspwm/ && ls -1'
	alias keys='$EDITOR $HOME/.config/sxhkd/sxhkdrc'
	alias bar='$EDITOR $HOME/.config/polybar/config.ini'
	alias barc='$EDITOR $HOME/.config/polybar/config.ini'
	alias wbar='cd $HOME/.config/polybar && ls'
else
	alias grep='grep --color=auto'
	alias ls='ls --group-directories-first --color=auto'
fi

# prompt
case $KSH_VERSION in
*'PD KSH'*)	# OpenBSD ksh, oksh
	PS1='\[\033[1;90m\][\[\033[1;94m\] \W \[\033[1;90m\]]\[\033[m\] \$\[\033[m\] '
	;;
*)	# ksh93 has no \W and no \[ \], but expands commands in PS1
	_dir()
	{
		case $PWD in
		"$HOME")	echo '~' ;;
		/)		echo / ;;
		*)		echo "${PWD##*/}" ;;
		esac
	}
	_e=$(printf '\033')
	PS1="$_e[1;90m[$_e[1;94m \$(_dir) $_e[1;90m]$_e[m \$$_e[m "
	unset _e
	;;
esac

# history (OpenBSD ksh keeps none without a file; ksh93 has its own format)
case $KSH_VERSION in
*'PD KSH'*)	HISTFILE=$HOME/.ksh_history ;;
*)		HISTFILE=$HOME/.sh_history ;;
esac
HISTSIZE=1000

# vi mode; Ctrl-L clears the screen by itself, Tab completes
set -o vi
case $KSH_VERSION in
*'PD KSH'*)	set -o vi-tabcomplete ;;
esac

# ksh has no key macros in insert mode, so Ctrl-T for tmux becomes: Esc @ t
alias _t='Itmux
'

# archive extractor
ex()
{
	if [ -f "$1" ]; then
		case $1 in
			*.tar.bz2)	tar xjf "$1" ;;
			*.tar.gz)	tar xzf "$1" ;;
			*.bz2)		bunzip2 "$1" ;;
			*.rar)		unrar x "$1" ;;
			*.gz)		gunzip "$1" ;;
			*.tar)		tar xf "$1" ;;
			*.tbz2)		tar xjf "$1" ;;
			*.tgz)		tar xzf "$1" ;;
			*.zip)		unzip "$1" ;;
			*.Z)		uncompress "$1" ;;
			*.7z)		7z x "$1" ;;
			*)		echo "'$1' cannot be extracted via ex()" ;;
		esac
	else
		echo "'$1' is not a valid file"
	fi
}
