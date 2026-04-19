#!/usr/bin/env bash

set -eu

pane_id="${1:?pane_id required}"
mouse_y_raw="${2:?mouse_y required}"

sidebar_marker() {
  local pane_target="$1"
  tmux display-message -p -t "$pane_target" '#{pane_start_command}' 2>/dev/null | grep -q 'sidebar-render\.sh'
}

focus_main_pane() {
  local window_target="$1"
  local main_pane

  main_pane="$(tmux list-panes -t "$window_target" -F '#{pane_id}|#{pane_start_command}|#{pane_active}' \
    | awk -F'|' '$2 !~ /sidebar-render\.sh/ && $3 == 1 { print $1; exit }')"

  if [ -z "$main_pane" ]; then
    main_pane="$(tmux list-panes -t "$window_target" -F '#{pane_id}|#{pane_start_command}' \
      | awk -F'|' '$2 !~ /sidebar-render\.sh/ { print $1; exit }')"
  fi

  [ -n "$main_pane" ] && tmux select-pane -t "$main_pane" 2>/dev/null || true
}

main_pane_for_window() {
  local window_target="$1"
  tmux list-panes -t "$window_target" -F '#{pane_id}|#{pane_start_command}|#{pane_active}' \
    | awk -F'|' '$2 !~ /sidebar-render\.sh/ && $3 == 1 { print $1; exit }'
}

main_path_for_window() {
  local window_target="$1"
  local main_pane
  main_pane="$(main_pane_for_window "$window_target")"

  if [ -z "$main_pane" ]; then
    main_pane="$(tmux list-panes -t "$window_target" -F '#{pane_id} #{@is_sidebar}' \
      | awk '$2 != 1 { print $1; exit }')"
  fi

  if [ -n "$main_pane" ]; then
    tmux display-message -p -t "$main_pane" '#{pane_current_path}' 2>/dev/null || pwd
  else
    pwd
  fi
}

if ! sidebar_marker "$pane_id"; then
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

kind="$(printf '%s' "$entry" | cut -d'|' -f2 2>/dev/null || true)"
target="$(printf '%s' "$entry" | cut -d'|' -f3- 2>/dev/null || true)"
action_name="$(printf '%s' "$entry" | cut -d'|' -f3 2>/dev/null || true)"
action_target="$(printf '%s' "$entry" | cut -d'|' -f4- 2>/dev/null || true)"

case "$kind" in
  session)
    tmux switch-client -t "$target" 2>/dev/null || true
    focus_main_pane "$target:"
    ;;
  window)
    tmux select-window -t "$target" 2>/dev/null || true
    focus_main_pane "$target"
    ;;
  action)
    case "$action_name" in
      new_window)
        new_path="$(main_path_for_window "$action_target")"
        tmux new-window -c "$new_path" 2>/dev/null || true
        ;;
      split_vertical)
        new_path="$(main_path_for_window "$action_target")"
        tmux split-window -v -c "$new_path" -t "$action_target" 2>/dev/null || true
        ;;
      sessions_popup)
        tmux display-popup -E -x 0 -y 0 -w 30% -h 100% -T 'Sessions' "tmux choose-tree -sZw" 2>/dev/null || true
        ;;
      *)
        ;;
    esac
    focus_main_pane "$(tmux display-message -p -t "$pane_id" '#{window_id}')"
    ;;
  *)
    focus_main_pane "$(tmux display-message -p -t "$pane_id" '#{window_id}')"
    ;;
esac

bash "$HOME/.tmux/sidebar-ensure.sh" "$(tmux show-option -gvq @sidebar_width 2>/dev/null || echo 32)" >/dev/null 2>&1 || true
bash "$HOME/.tmux/sidebar-refresh.sh" >/dev/null 2>&1 || true
