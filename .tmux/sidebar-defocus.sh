#!/usr/bin/env bash

set -eu

pane_id="${1:-}"
[ -n "$pane_id" ] || exit 0

is_sidebar="$(tmux display-message -p -t "$pane_id" '#{@is_sidebar}' 2>/dev/null || echo 0)"
[ "$is_sidebar" = "1" ] || exit 0

window_id="$(tmux display-message -p -t "$pane_id" '#{window_id}' 2>/dev/null || true)"
[ -n "$window_id" ] || exit 0

main_pane="$(tmux list-panes -t "$window_id" -F '#{pane_id} #{@is_sidebar} #{pane_active}' \
  | awk '$2 != 1 && $3 == 1 { print $1; exit }')"

if [ -z "$main_pane" ]; then
  main_pane="$(tmux list-panes -t "$window_id" -F '#{pane_id} #{@is_sidebar}' \
    | awk '$2 != 1 { print $1; exit }')"
fi

[ -n "$main_pane" ] && tmux select-pane -t "$main_pane" 2>/dev/null || true
