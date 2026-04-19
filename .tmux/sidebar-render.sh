#!/usr/bin/env bash

set -eu

text='\033[38;2;205;214;244m'
sub='\033[38;2;166;173;200m'
muted='\033[38;2;108;112;134m'
blue='\033[38;2;137;180;250m'
mauve='\033[38;2;203;166;247m'
reset='\033[0m'
bold='\033[1m'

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

current_session="$(tmux display-message -p '#S' 2>/dev/null || echo '')"
current_window_id="$(tmux display-message -p '#{window_id}' 2>/dev/null || echo '')"
current_path="$(tmux display-message -p '#{pane_current_path}' 2>/dev/null || echo '')"
current_pane_id="$(tmux display-message -p '#{pane_id}' 2>/dev/null || echo '')"
project="$(basename "$current_path" 2>/dev/null || echo '')"
branch="$(cd "$current_path" 2>/dev/null && git branch --show-current 2>/dev/null || true)"
pane_height="$(tmux display-message -p '#{pane_height}' 2>/dev/null || echo 40)"
map_file="$HOME/.tmux/sidebar-map-${current_pane_id#%}"
row=1
: > "$map_file"

printf '\033[2J\033[H\n'

if [ -n "$project" ]; then
  printf '  %b%b%s%b\n' "$text" "$bold" "$(tmax 20 "$project")" "$reset"
  row=$((row + 1))
  if [ -n "$branch" ]; then
    printf '  %b%s%b\n' "$muted" "$(tmax 20 "$branch")" "$reset"
    row=$((row + 1))
  fi
  printf '\n'
  row=$((row + 1))
fi

printf '  %bspaces%b\n' "$muted" "$reset"
row=$((row + 1))
while IFS= read -r session; do
  [ -n "$session" ] || continue
  short="$(tmax 20 "$session")"
  if [ "$session" = "$current_session" ]; then
    printf '  %b› %b%b%s%b\n' "$mauve" "$text" "$bold" "$short" "$reset"
  else
    printf '    %b%s%b\n' "$sub" "$short" "$reset"
  fi
  printf '%s|session|%s\n' "$row" "$session" >> "$map_file"
  row=$((row + 1))
done <<EOF
$(tmux list-sessions -F '#{session_name}' 2>/dev/null || true)
EOF

printf '\n'
row=$((row + 1))
printf '  %btabs%b\n' "$muted" "$reset"
row=$((row + 1))
while IFS='|' read -r win_id win_index win_name win_active; do
  [ -n "$win_id" ] || continue
  label="$(tmax 17 "$win_name")"
  if [ "$win_id" = "$current_window_id" ] || [ "$win_active" = "1" ]; then
    printf '  %b› %b%b%s. %s%b\n' "$blue" "$text" "$bold" "$win_index" "$label" "$reset"
  else
    printf '    %b%s.%b %b%s%b\n' "$muted" "$win_index" "$reset" "$sub" "$label" "$reset"
  fi
  printf '%s|window|%s\n' "$row" "$win_id" >> "$map_file"
  row=$((row + 1))
done <<EOF
$(tmux list-windows -t "$current_session" -F '#{window_id}|#{window_index}|#{window_name}|#{window_active}' 2>/dev/null || true)
EOF

help_start=$((pane_height - 6))
if [ "$help_start" -lt $((row + 1)) ]; then
  printf '\n'
else
  printf '\033[%s;1H' "$help_start"
fi

printf '  %bhelp%b\n' "$muted" "$reset"
printf '  %bsessions%b C-s S\n' "$sub" "$reset"
printf '  %bnew tab%b  C-s c\n' "$sub" "$reset"

exec tail -f /dev/null
