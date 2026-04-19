#!/usr/bin/env bash

set -eu

text='\033[38;2;205;214;244m'
sub='\033[38;2;166;173;200m'
muted='\033[38;2;108;112;134m'
blue='\033[38;2;137;180;250m'
mauve='\033[38;2;203;166;247m'
green='\033[38;2;166;227;161m'
yellow='\033[38;2;249;226;175m'
reset='\033[0m'
bold='\033[1m'

state_dir="$HOME/.tmux"
token_file="$state_dir/sidebar-refresh.token"
mkdir -p "$state_dir"
[ -f "$token_file" ] || printf '0\n' > "$token_file"

safe_width() {
  local n="$1"
  if [ "$n" -lt 8 ]; then
    printf '8'
  else
    printf '%s' "$n"
  fi
}

tmax() {
  local width="$1"
  local s="$2"
  local n=${#s}
  if [ "$n" -le "$width" ]; then
    printf '%s' "$s"
  else
    printf '%s…' "${s:0:$((width-1))}"
  fi
}

render() {
  local pane_target current_session current_window_id active_window_id current_window_name current_path current_pane_id
  local project branch pane_height pane_width content_width map_file row help_block help_start session_count window_count

  pane_target="${TMUX_PANE:-$(tmux display-message -p '#{pane_id}' 2>/dev/null || echo '')}"
  current_pane_id="$pane_target"
  current_session="$(tmux display-message -p -t "$pane_target" '#S' 2>/dev/null || echo '')"
  current_window_id="$(tmux display-message -p -t "$pane_target" '#{window_id}' 2>/dev/null || echo '')"
  current_window_name="$(tmux display-message -p -t "$pane_target" '#W' 2>/dev/null || echo '')"
  current_path="$(tmux display-message -p -t "$pane_target" '#{pane_current_path}' 2>/dev/null || echo '')"
  active_window_id="$(tmux list-windows -t "$current_session" -F '#{window_id} #{window_active}' 2>/dev/null | awk '$2 == 1 { print $1; exit }')"
  project="$(basename "$current_path" 2>/dev/null || echo '')"
  branch="$(cd "$current_path" 2>/dev/null && git branch --show-current 2>/dev/null || true)"
  pane_height="$(tmux display-message -p -t "$pane_target" '#{pane_height}' 2>/dev/null || echo 40)"
  pane_width="$(tmux display-message -p -t "$pane_target" '#{pane_width}' 2>/dev/null || echo 32)"
  content_width="$(safe_width $((pane_width - 6)))"
  map_file="$HOME/.tmux/sidebar-map-${current_pane_id#%}"
  session_count="$(tmux list-sessions 2>/dev/null | wc -l | tr -d ' ')"
  window_count="$(tmux list-windows -t "$current_session" 2>/dev/null | wc -l | tr -d ' ')"
  row=1
  : > "$map_file"

  print_blank() {
    printf '\n'
    row=$((row + 1))
  }

  print_section() {
    local label="$1"
    printf '  %b%s%b\n' "$muted" "$(tmax "$content_width" "$label")" "$reset"
    row=$((row + 1))
  }

  print_kv() {
    local color="$1"
    local value="$2"
    printf '  %b%s%b\n' "$color" "$(tmax "$content_width" "$value")" "$reset"
    row=$((row + 1))
  }

  print_action_row() {
    local label="$1"
    local key_hint="$2"
    local action_kind="$3"
    local action_target="$4"
    local label_space
    local line

    label_space=$((content_width - ${#key_hint} - 1))
    if [ "$label_space" -lt 8 ]; then
      line="$(tmax "$content_width" "$label $key_hint")"
    else
      line="$(printf '%-*s %s' "$label_space" "$(tmax "$label_space" "$label")" "$key_hint")"
    fi

    printf '  %b%s%b\n' "$sub" "$line" "$reset"
    printf '%s|action|%s|%s\n' "$row" "$action_kind" "$action_target" >> "$map_file"
    row=$((row + 1))
  }

  print_session_row() {
    local session="$1"
    if [ "$session" = "$current_session" ]; then
      printf '  %b● %b%b%s%b\n' "$mauve" "$text" "$bold" "$(tmax "$((content_width - 2))" "$session")" "$reset"
    else
      printf '    %b%s%b\n' "$sub" "$(tmax "$content_width" "$session")" "$reset"
    fi
    printf '%s|session|%s\n' "$row" "$session" >> "$map_file"
    row=$((row + 1))
  }

  print_window_row() {
    local win_id="$1"
    local win_index="$2"
    local win_name="$3"
    local win_active="$4"
    local title prefix max_title

    prefix="$win_index"
    max_title=$((content_width - ${#prefix} - 4))
    [ "$max_title" -lt 8 ] && max_title=8
    title="$(tmax "$max_title" "$win_name")"

    if [ "$win_id" = "$active_window_id" ] || [ "$win_active" = '1' ]; then
      printf '  %b[%s] %b%b%s%b\n' "$blue" "$prefix" "$text" "$bold" "$title" "$reset"
    else
      printf '    %b%s%b  %b%s%b\n' "$muted" "$prefix" "$reset" "$sub" "$title" "$reset"
    fi
    printf '%s|window|%s\n' "$row" "$win_id" >> "$map_file"
    row=$((row + 1))
  }

  print_help_line() {
    local label="$1"
    local key="${2:-}"
    local line_width=$((content_width - 1))
    printf '  %b• %s%b\n' "$muted" "$(tmax "$line_width" "$label $key")" "$reset"
    row=$((row + 1))
  }

  printf '\033[?25l\033[2J\033[H'

  print_section 'workspace'
  if [ -n "$project" ]; then
    print_kv "$text$bold" "$project"
  else
    print_kv "$text$bold" "$current_session"
  fi
  [ -n "$branch" ] && print_kv "$muted" "$branch"
  print_kv "$muted" "$current_window_name"
  print_blank

  print_section 'actions'
  print_action_row '+ new tab' 'c' 'new_window' "$current_window_id"
  print_action_row '+ split down' '-' 'split_vertical' "$current_window_id"
  print_action_row 'open sessions' 'S' 'sessions_popup' "$current_session"
  print_blank

  print_section "spaces • ${session_count}"
  while IFS= read -r session; do
    [ -n "$session" ] || continue
    print_session_row "$session"
  done <<EOF
$(tmux list-sessions -F '#{session_name}' 2>/dev/null || true)
EOF

  print_blank
  print_section "tabs • ${window_count}"
  while IFS='|' read -r win_id win_index win_name win_active; do
    [ -n "$win_id" ] || continue
    print_window_row "$win_id" "$win_index" "$win_name" "$win_active"
  done <<EOF
$(tmux list-windows -t "$current_session" -F '#{window_id}|#{window_index}|#{window_name}|#{window_active}' 2>/dev/null || true)
EOF

  help_block=8
  help_start=$((pane_height - help_block))
  if [ "$help_start" -ge $((row + 2)) ]; then
    printf '\033[%s;1H' "$help_start"
    row="$help_start"
    print_section 'remember'
    print_help_line 'click to switch'
    print_help_line 'space opens actions'
    print_help_line '? shows full help'
    print_help_line 'arrows move panes'
    print_help_line 'r reloads config'
  fi

  return 0
}

if [ "${SIDEBAR_ONCE:-0}" = "1" ]; then
  render
  exit 0
fi

pane_target="${TMUX_PANE:-}"
last_token=''
last_context=''
while :; do
  token="$(cat "$token_file" 2>/dev/null || echo 0)"
  context="$(
    current_session="$(tmux display-message -p -t "$pane_target" '#S' 2>/dev/null || echo '')"
    active_window_id="$(tmux list-windows -t "$current_session" -F '#{window_id} #{window_active}' 2>/dev/null | awk '$2 == 1 { print $1; exit }')"
    pane_width="$(tmux display-message -p -t "$pane_target" '#{pane_width}' 2>/dev/null || echo '')"
    pane_height="$(tmux display-message -p -t "$pane_target" '#{pane_height}' 2>/dev/null || echo '')"
    pane_path="$(tmux display-message -p -t "$pane_target" '#{pane_current_path}' 2>/dev/null || echo '')"
    window_list="$(tmux list-windows -t "$current_session" -F '#{window_id}:#{window_name}:#{window_active}' 2>/dev/null | tr '\n' ';')"
    session_list="$(tmux list-sessions -F '#{session_name}' 2>/dev/null | tr '\n' ';')"
    printf '%s' "$current_session:$active_window_id:$pane_target:$pane_width:$pane_height:$pane_path:$window_list:$session_list"
  )"
  if [ "$token" != "$last_token" ] || [ "$context" != "$last_context" ]; then
    render
    last_token="$token"
    last_context="$context"
  fi
  sleep 0.15
done
