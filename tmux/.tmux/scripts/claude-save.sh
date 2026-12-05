#!/usr/bin/env bash
# tmux-resurrect post-save hook: record which tmux pane runs which Claude Code session.
# Output: <resurrect dir>/claude_sessions.tsv  (target \t cwd \t sessionId|AGENTS \t name)
#   target "-" = background session (claude agents); recorded but not auto-launched
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
# same lookup order as tmux-resurrect
dir=$(tmux show-option -gqv @resurrect-dir); dir="${dir/#\~/$HOME}"
if [ -z "$dir" ]; then
  dir="${XDG_DATA_HOME:-$HOME/.local/share}/tmux/resurrect"
  [ -d "$HOME/.tmux/resurrect" ] && dir="$HOME/.tmux/resurrect"
fi
mkdir -p "$dir"
out="$dir/claude_sessions.tsv"; tmp="$out.tmp"

# pane shell pid -> session:window.pane  (bash 3.2 has no assoc arrays)
panes=$(tmux list-panes -a -F '#{pane_pid} #{session_name}:#{window_index}.#{pane_index}')

: > "$tmp"
for f in "${CLAUDE_SESSIONS_DIR:-$HOME/.claude/sessions}"/*.json; do
  [ -e "$f" ] || continue
  pid=$(jq -r '.pid // empty' "$f"); [ -n "$pid" ] && kill -0 "$pid" 2>/dev/null || continue
  # walk up the process tree until we hit a tmux pane's shell
  p=$pid; target=
  for _ in 1 2 3 4 5 6 7 8; do
    target=$(awk -v p="$p" '$1==p{print $2; exit}' <<<"$panes"); [ -n "$target" ] && break
    p=$(ps -o ppid= -p "$p" 2>/dev/null | tr -d ' '); [ -z "$p" ] || [ "$p" -le 1 ] && break
  done
  [ -n "$target" ] || target=-
  jq -r --arg t "$target" '[$t, .cwd, .sessionId, (.name // "")] | @tsv' "$f" >> "$tmp"
done

# panes running the `claude agents` dashboard
while read -r ppid target cwd; do
  pgrep -P "$ppid" -f '(^|/)claude agents' >/dev/null && printf '%s\t%s\tAGENTS\tclaude agents\n' "$target" "$cwd" >> "$tmp"
done <<<"$(tmux list-panes -a -F '#{pane_pid} #{session_name}:#{window_index}.#{pane_index} #{pane_current_path}')"

# don't clobber a good save with an empty one (e.g. right after a reboot)
if [ -s "$tmp" ]; then sort "$tmp" > "$out"; cp "$out" "$dir/claude_sessions_$(date +%Y%m%dT%H%M%S).tsv"; fi
rm -f "$tmp"
