#!/usr/bin/env bash

set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TEST_HOME="$(mktemp -d)"
SOCK="tmux-sidebar-test-$$-$RANDOM"
SESSION="sidebar-test"

cleanup() {
  env HOME="$TEST_HOME" tmux -L "$SOCK" kill-server >/dev/null 2>&1 || true
  rm -rf "$TEST_HOME"
}
trap cleanup EXIT

mkdir -p "$TEST_HOME/.tmux"
cp "$REPO_DIR/.tmux.conf" "$TEST_HOME/.tmux.conf"
cp -R "$REPO_DIR/.tmux/." "$TEST_HOME/.tmux/"
mkdir -p "$TEST_HOME/.tmux/plugins/tpm"
cat > "$TEST_HOME/.tmux/plugins/tpm/tpm" <<'EOF'
#!/usr/bin/env bash
exit 0
EOF
chmod +x "$TEST_HOME/.tmux/plugins/tpm/tpm"
chmod +x "$TEST_HOME/.tmux"/*.sh

run_tmux() {
  env HOME="$TEST_HOME" tmux -L "$SOCK" "$@"
}

wait_for() {
  local timeout_secs="$1"
  shift
  local deadline=$((SECONDS + timeout_secs))
  while ! "$@"; do
    if [ "$SECONDS" -ge "$deadline" ]; then
      return 1
    fi
    sleep 0.2
  done
}

assert_contains() {
  local haystack="$1"
  local needle="$2"
  local msg="$3"
  if [[ "$haystack" != *"$needle"* ]]; then
    echo "FAIL: $msg" >&2
    echo "Expected to find: $needle" >&2
    echo "In:" >&2
    printf '%s\n' "$haystack" >&2
    exit 1
  fi
}

assert_not_contains() {
  local haystack="$1"
  local needle="$2"
  local msg="$3"
  if [[ "$haystack" == *"$needle"* ]]; then
    echo "FAIL: $msg" >&2
    echo "Did not expect to find: $needle" >&2
    echo "In:" >&2
    printf '%s\n' "$haystack" >&2
    exit 1
  fi
}

sidebar_pane_for_window() {
  local window_target="$1"
  run_tmux list-panes -t "$window_target" -F '#{pane_id} #{@is_sidebar}' | awk '$2 == 1 { print $1; exit }'
}

main_pane_for_window() {
  local window_target="$1"
  run_tmux list-panes -t "$window_target" -F '#{pane_id} #{@is_sidebar}' | awk '$2 != 1 { print $1; exit }'
}

sidebar_capture() {
  local pane_id="$1"
  run_tmux capture-pane -p -t "$pane_id"
}

sidebar_map_file() {
  local pane_id="$1"
  printf '%s/.tmux/sidebar-map-%s' "$TEST_HOME" "${pane_id#%}"
}

pane_has_text() {
  local pane_id="$1"
  local text="$2"
  local capture
  capture="$(sidebar_capture "$pane_id")"
  [[ "$capture" == *"$text"* ]]
}

active_window_index() {
  run_tmux list-windows -t "$SESSION" -F '#{window_index} #{window_active}' | awk '$2 == 1 { print $1; exit }'
}

active_window_is() {
  local expected="$1"
  [ "$(active_window_index)" = "$expected" ]
}

setup_server() {
  run_tmux new-session -d -s "$SESSION" -x 140 -y 40 'sleep 300'
  run_tmux source-file "$TEST_HOME/.tmux.conf"
  sleep 1
  run_tmux rename-window -t "$SESSION":1 alpha
  run_tmux new-window -t "$SESSION": -n beta 'sleep 300'
  sleep 1
}

test_single_sidebar_per_window() {
  echo 'test: one sidebar per window'
  local count1 count2 width1 width2
  count1="$(run_tmux list-panes -t "$SESSION":1 -F '#{@is_sidebar}' | awk '$1 == 1 { c++ } END { print c + 0 }')"
  count2="$(run_tmux list-panes -t "$SESSION":2 -F '#{@is_sidebar}' | awk '$1 == 1 { c++ } END { print c + 0 }')"
  [ "$count1" = 1 ] || { echo "FAIL: window 1 sidebar count = $count1" >&2; exit 1; }
  [ "$count2" = 1 ] || { echo "FAIL: window 2 sidebar count = $count2" >&2; exit 1; }

  width1="$(run_tmux display-message -p -t "$(sidebar_pane_for_window "$SESSION":1)" '#{pane_width}')"
  width2="$(run_tmux display-message -p -t "$(sidebar_pane_for_window "$SESSION":2)" '#{pane_width}')"
  [ "$width1" = 32 ] || { echo "FAIL: window 1 sidebar width = $width1" >&2; exit 1; }
  [ "$width2" = 32 ] || { echo "FAIL: window 2 sidebar width = $width2" >&2; exit 1; }
}

test_sidebar_map_belongs_to_sidebar_pane() {
  echo 'test: sidebar map belongs to sidebar pane'
  local sid1 sid2 map1 map2
  sid1="$(sidebar_pane_for_window "$SESSION":1)"
  sid2="$(sidebar_pane_for_window "$SESSION":2)"
  map1="$(sidebar_map_file "$sid1")"
  map2="$(sidebar_map_file "$sid2")"

  wait_for 5 test -f "$map1" || { echo "FAIL: missing map file $map1" >&2; exit 1; }
  wait_for 5 test -f "$map2" || { echo "FAIL: missing map file $map2" >&2; exit 1; }

  assert_contains "$(cat "$map1")" '|window|' 'window rows should exist in first sidebar map'
  assert_contains "$(cat "$map2")" '|window|' 'window rows should exist in second sidebar map'
}

test_active_tab_updates_on_window_switch() {
  echo 'test: active tab updates on switch'
  local sid1 sid2 capture
  sid1="$(sidebar_pane_for_window "$SESSION":1)"
  sid2="$(sidebar_pane_for_window "$SESSION":2)"

  wait_for 5 pane_has_text "$sid2" '› 2. beta' \
    || { echo 'FAIL: beta should be active initially' >&2; exit 1; }

  run_tmux select-window -t "$SESSION":1

  wait_for 5 pane_has_text "$sid1" '› 1. alpha' \
    || { echo 'FAIL: alpha should become active after switch' >&2; exit 1; }

  capture="$(sidebar_capture "$sid1")"
  assert_contains "$capture" '› 1. alpha' 'alpha should be marked active'
  assert_not_contains "$capture" '› 2. beta' 'beta should not stay marked active'
}

test_clicking_sidebar_switches_windows() {
  echo 'test: clicking sidebar switches windows'
  local sid1 map row mouse_y
  run_tmux select-window -t "$SESSION":1
  sid1="$(sidebar_pane_for_window "$SESSION":1)"
  map="$(sidebar_map_file "$sid1")"

  wait_for 5 grep -q '|window|' "$map" || { echo 'FAIL: sidebar map did not populate' >&2; exit 1; }
  row="$(awk -F'|' '$2 == "window" { print $1 }' "$map" | sed -n '2p')"
  [ -n "$row" ] || { echo 'FAIL: could not find second window row' >&2; exit 1; }
  mouse_y=$((row - 1))

  run_tmux run-shell "HOME='$TEST_HOME' $TEST_HOME/.tmux/sidebar-click.sh '$sid1' '$mouse_y'"

  wait_for 5 active_window_is 2 \
    || { echo 'FAIL: clicking sidebar should activate window 2' >&2; exit 1; }
}

setup_server
test_single_sidebar_per_window
test_sidebar_map_belongs_to_sidebar_pane
test_active_tab_updates_on_window_switch
test_clicking_sidebar_switches_windows

echo 'PASS: sidebar tests passed'
