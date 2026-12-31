#
# ~/.bashrc
#

# If not running interactively, don't do anything
[[ $- != *i* ]] && return

alias ls='ls --color=auto'
alias grep='grep --color=auto'
PS1='[\u@\h \W]\$ '


# Added by Antigravity CLI installer
export PATH="/home/undertaker86/.local/bin:$PATH"
export PATH="/home/undertaker86/.local/bin:$PATH"
. "$HOME/.cargo/env"

eval "$(thefuck --alias)"
export PATH="/home/undertaker86/flutter/bin:$PATH"
