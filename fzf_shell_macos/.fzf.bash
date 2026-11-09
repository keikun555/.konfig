# Setup fzf
# ---------
if [[ ! "$PATH" == */Users/kei/.konfig/vim/.vim/plugged/fzf/bin* ]]; then
  PATH="${PATH:+${PATH}:}/Users/kei/.konfig/vim/.vim/plugged/fzf/bin"
fi

eval "$(fzf --bash)"
