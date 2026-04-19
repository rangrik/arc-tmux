#!/usr/bin/env bash

set -eu

pane_id="${1:-}"
[ -n "$pane_id" ] || exit 0

pane_cmd="$(tmux display-message -p -t "$pane_id" '#{pane_start_command}' 2>/dev/null || true)"
printf '%s' "$pane_cmd" | grep -q 'sidebar-render\.sh' || exit 0

window_id="$(tmux display-message -p -t "$pane_id" '#{window_id}' 2>/dev/null || true)"
[ -n "$window_id" ] || exit 0

main_pane="$(tmux list-panes -t "$window_id" -F '#{pane_id}|#{pane_start_command}|#{pane_active}' \
  | awk -F'|' '$2 !~ /sidebar-render\.sh/ && $3 == 1 { print $1; exit }')"

if [ -z "$main_pane" ]; then
  main_pane="$(tmux list-panes -t "$window_id" -F '#{pane_id}|#{pane_start_command}' \
    | awk -F'|' '$2 !~ /sidebar-render\.sh/ { print $1; exit }')"
fi

[ -n "$main_pane" ] && tmux select-pane -t "$main_pane" 2>/dev/null || true
