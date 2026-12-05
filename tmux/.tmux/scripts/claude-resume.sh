#!/usr/bin/env bash
# tmux-resurrect post-restore hook: resume each saved Claude Code session in its pane.
# Only types into panes that are sitting at a shell prompt.
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
# same lookup order as tmux-resurrect
dir=$(tmux show-option -gqv @resurrect-dir); dir="${dir/#\~/$HOME}"
if [ -z "$dir" ]; then
  dir="${XDG_DATA_HOME:-$HOME/.local/share}/tmux/resurrect"
  [ -d "$HOME/.tmux/resurrect" ] && dir="$HOME/.tmux/resurrect"
fi
in="${1:-$dir/claude_sessions.tsv}"
[ -f "$in" ] || { echo "no $in"; exit 0; }

sleep 1  # let restored shells reach their prompts

# resurrect re-applies each window's saved layout string; windows nobody has viewed keep
# that old, smaller layout even though tmux reports the window at full size, and tmux won't
# relayout them on visit. Force a resize so panes (and the programs we start) get full size.
tmux list-windows -a -F '#{session_name}:#{window_index} #{window_width} #{window_height} #{window_layout}' |
while read -r w ww wh lay; do
  root=$(cut -d, -f2 <<<"$lay")
  if [ "$root" != "${ww}x${wh}" ]; then
    tmux resize-window -t "$w" -x "$ww" -y "$wh" && tmux set-option -wu -t "$w" window-size
  fi
done
while IFS=$'\t' read -r target cwd sid name; do
  [ -n "$sid" ] || continue
  if [ "$target" = - ]; then bg="$bg\n  cd $(printf %q "$cwd") && claude --resume $sid   # $name"; continue; fi
  if [ "$sid" = AGENTS ]; then run="claude agents"; else run="claude --resume $sid"; fi
  cmd=$(tmux display-message -p -t "$target" '#{pane_current_command}' 2>/dev/null) || { echo "skip $target: no such pane"; continue; }
  case "$cmd" in
    zsh|bash|fish|sh|-zsh|-bash)
      tmux send-keys -t "$target" "cd $(printf %q "$cwd") && $run" Enter
      echo "resumed $target ($name)";;
    *) echo "skip $target: running $cmd";;
  esac
done < "$in"
[ -n "$bg" ] && printf "background sessions (not auto-launched):$bg\n"
exit 0
