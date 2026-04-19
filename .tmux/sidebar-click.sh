#!/usr/bin/env bash

set -eu

pane_id="${1:?pane_id required}"
mouse_y_raw="${2:?mouse_y required}"

focus_main_pane() {
  local window_target="$1"
  local main_pane

  main_pane="$(tmux list-panes -t "$window_target" -F '#{pane_id} #{@is_sidebar} #{pane_active}' \
    | awk '$2 != 1 && $3 == 1 { print $1; exit }')"

  if [ -z "$main_pane" ]; then
    main_pane="$(tmux list-panes -t "$window_target" -F '#{pane_id} #{@is_sidebar}' \
      | awk '$2 != 1 { print $1; exit }')"
  fi

  [ -n "$main_pane" ] && tmux select-pane -t "$main_pane" 2>/dev/null || true
}

is_sidebar="$(tmux display-message -p -t "$pane_id" '#{@is_sidebar}' 2>/dev/null || echo 0)"

if [ "$is_sidebar" != "1" ]; then
  tmux select-pane -t "$pane_id" 2>/dev/null || true
  tmux send-keys -M 2>/dev/null || true
  exit 0
fi

pane_top="$(tmux display-message -p -t "$pane_id" '#{pane_top}' 2>/dev/null || echo 0)"
pane_bottom="$(tmux display-message -p -t "$pane_id" '#{pane_bottom}' 2>/dev/null || echo 0)"
row="$mouse_y_raw"
if [ "$mouse_y_raw" -ge "$pane_top" ] && [ "$mouse_y_raw" -le "$pane_bottom" ]; then
  row=$((mouse_y_raw - pane_top + 1))
fi

map_file="$HOME/.tmux/sidebar-map-${pane_id#%}"
entry=''
if [ -f "$map_file" ]; then
  entry="$(awk -F'|' -v row="$row" '$1 == row { print $0; exit }' "$map_file")"
fi

kind="$(printf '%s' "$entry" | cut -d'|' -f2- 2>/dev/null || true)"
target="$(printf '%s' "$entry" | cut -d'|' -f3- 2>/dev/null || true)"

case "$kind" in
  session)
    tmux switch-client -t "$target" 2>/dev/null || true
    focus_main_pane "$target:"
    ;;
  window)
    tmux select-window -t "$target" 2>/dev/null || true
    focus_main_pane "$target"
    ;;
  *)
    focus_main_pane "$(tmux display-message -p -t "$pane_id" '#{window_id}')"
    ;;
esac

bash "$HOME/.tmux/sidebar-refresh.sh" >/dev/null 2>&1 || true
