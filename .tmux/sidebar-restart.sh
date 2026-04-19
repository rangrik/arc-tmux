#!/usr/bin/env bash

set -eu

width="${1:-32}"

tmux list-panes -s -F '#{pane_id}|#{pane_start_command}|#{@is_sidebar}' 2>/dev/null \
  | awk -F'|' '$2 ~ /sidebar-render\.sh/ || $3 == 1 { print $1 }' \
  | while read -r pane_id; do
      [ -n "$pane_id" ] || continue
      tmux kill-pane -t "$pane_id" 2>/dev/null || true
    done

bash "$HOME/.tmux/sidebar-ensure.sh" "$width" >/dev/null 2>&1 || true
bash "$HOME/.tmux/sidebar-refresh.sh" >/dev/null 2>&1 || true
