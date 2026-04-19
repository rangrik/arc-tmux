#!/usr/bin/env bash

set -eu

session="$(tmux display-message -p '#S' 2>/dev/null || true)"
if [ -z "$session" ]; then
  session="$(tmux list-sessions -F '#{session_name}' 2>/dev/null | head -n 1 || true)"
fi

[ -n "$session" ] || exit 0

while IFS= read -r pane_id; do
  [ -n "$pane_id" ] || continue
  tmux respawn-pane -k -t "$pane_id" 'bash ~/.tmux/sidebar-render.sh' 2>/dev/null || true
done <<EOF
$(tmux list-panes -s -F '#{pane_id} #{@is_sidebar}' 2>/dev/null | awk '$2 == 1 { print $1 }')
EOF
