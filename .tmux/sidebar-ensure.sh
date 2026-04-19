#!/usr/bin/env bash

set -eu

width="${1:-28}"
session="$(tmux display-message -p '#S' 2>/dev/null || true)"
current_pane="$(tmux display-message -p '#{pane_id}' 2>/dev/null || true)"

if [ -z "$session" ]; then
  session="$(tmux list-sessions -F '#{session_name}' 2>/dev/null | head -n 1 || true)"
fi

[ -n "$session" ] || exit 0

while IFS='|' read -r window_id window_width; do
  [ -n "$window_id" ] || continue

  sidebar_panes="$(tmux list-panes -t "$window_id" -F '#{pane_id}|#{pane_left}|#{@is_sidebar}|#{pane_start_command}' \
    | awk -F'|' '$3 == 1 || $4 ~ /sidebar-render\.sh/ { print }' \
    | sort -t'|' -k2,2n || true)"

  keep_sidebar=''
  if [ -n "$sidebar_panes" ]; then
    keep_sidebar="$(printf '%s\n' "$sidebar_panes" | head -n 1 | cut -d'|' -f1)"
    while IFS='|' read -r pane_id _rest; do
      [ -n "$pane_id" ] || continue
      [ "$pane_id" = "$keep_sidebar" ] && continue
      tmux kill-pane -t "$pane_id" 2>/dev/null || true
    done <<EOF_KILL
$(printf '%s\n' "$sidebar_panes" | tail -n +2)
EOF_KILL
  fi

  if [ -z "$keep_sidebar" ] && [ "${window_width:-0}" -ge $((width + 40)) ]; then
    keep_sidebar="$(tmux split-window -h -b -l "$width" -t "$window_id" -P -F '#{pane_id}' 'bash ~/.tmux/sidebar-render.sh' 2>/dev/null || true)"
  fi

  [ -n "$keep_sidebar" ] || continue
  tmux set-option -pt "$keep_sidebar" @is_sidebar 1
  tmux select-pane -t "$keep_sidebar" -T 'sidebar' 2>/dev/null || true
  tmux select-pane -t "$keep_sidebar" -P 'bg=#1e1e2e,fg=#cdd6f4' 2>/dev/null || true
  tmux resize-pane -t "$keep_sidebar" -x "$width" 2>/dev/null || true
done <<EOF
$(tmux list-windows -t "$session" -F '#{window_id}|#{window_width}' 2>/dev/null || true)
EOF

if [ -n "$current_pane" ] && [ "$(tmux display-message -p -t "$current_pane" '#{@is_sidebar}' 2>/dev/null || echo 0)" = "1" ]; then
  tmux last-pane 2>/dev/null || true
fi
