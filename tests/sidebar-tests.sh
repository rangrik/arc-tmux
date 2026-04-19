#!/usr/bin/env bash

set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TEST_HOME="$(mktemp -d)"
SOCK="tmux-sidebar-test-$$-$RANDOM"
SESSION="sidebar-test"
SOCKET_PATH=''
TMUX_ENV=''

cleanup() {
  env HOME="$TEST_HOME" tmux -L "$SOCK" kill-server >/dev/null 2>&1 || true
  rm -rf "$TEST_HOME" >/dev/null 2>&1 || true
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

strip_ansi() {
  perl -pe 's/\e\[[0-9;?]*[ -\/]*[@-~]//g'
}

sidebar_pane_for_window() {
  local window_target="$1"
  run_tmux list-panes -t "$window_target" -F '#{pane_id}|#{pane_start_command}' | awk -F'|' '$2 ~ /sidebar-render\.sh/ { print $1; exit }'
}

window_has_sidebar() {
  local window_target="$1"
  [ -n "$(sidebar_pane_for_window "$window_target")" ]
}

sidebar_map_file() {
  local pane_id="$1"
  printf '%s/.tmux/sidebar-map-%s' "$TEST_HOME" "${pane_id#%}"
}

render_output_file() {
  local pane_id="$1"
  printf '%s/.tmux/render-%s.txt' "$TEST_HOME" "${pane_id#%}"
}

sync_sidebar_state() {
  run_tmux set-option -guq @sidebar_ensuring >/dev/null 2>&1 || true
  env HOME="$TEST_HOME" TMUX="$TMUX_ENV" bash "$TEST_HOME/.tmux/sidebar-ensure.sh" 32
  sleep 0.5
}

render_sidebar_once() {
  local pane_id="$1"
  local output_file
  output_file="$(render_output_file "$pane_id")"
  env HOME="$TEST_HOME" TMUX="$TMUX_ENV" TMUX_PANE="$pane_id" SIDEBAR_ONCE=1 bash "$TEST_HOME/.tmux/sidebar-render.sh" > "$output_file"
  printf '%s' "$output_file"
}

active_window_index() {
  run_tmux list-windows -t "$SESSION" -F '#{window_index} #{window_active}' | awk '$2 == 1 { print $1; exit }'
}

active_window_is() {
  local expected="$1"
  [ "$(active_window_index)" = "$expected" ]
}

window_count_gt() {
  local min_count="$1"
  local count
  count="$(run_tmux list-windows -t "$SESSION" | wc -l | tr -d ' ')"
  [ "$count" -gt "$min_count" ]
}

setup_server() {
  run_tmux new-session -d -s "$SESSION" -x 140 -y 40 'sleep 300'
  SOCKET_PATH="$(run_tmux display-message -p '#{socket_path}')"
  TMUX_ENV="$SOCKET_PATH,999,0"
  run_tmux rename-window -t "$SESSION":1 alpha
  run_tmux new-window -t "$SESSION": -n beta 'sleep 300'
  run_tmux select-window -t "$SESSION":1
  sync_sidebar_state
  wait_for 5 window_has_sidebar "$SESSION":1 || { echo 'FAIL: sidebar did not appear for window 1' >&2; exit 1; }
}

test_sidebar_render_has_arc_sections() {
  echo 'test: render includes arc-style sections and actions'
  local sid output content map
  run_tmux select-window -t "$SESSION":1
  sync_sidebar_state
  sid="$(sidebar_pane_for_window "$SESSION":1)"
  [ -n "$sid" ] || { echo 'FAIL: missing sidebar pane for render test' >&2; exit 1; }

  output="$(render_sidebar_once "$sid")"
  content="$(strip_ansi < "$output")"
  map="$(sidebar_map_file "$sid")"

  assert_contains "$content" 'workspace' 'render should include workspace section'
  assert_contains "$content" 'actions' 'render should include actions section'
  assert_contains "$content" 'spaces •' 'render should include spaces section'
  assert_contains "$content" 'tabs •' 'render should include tabs section'
  assert_contains "$content" '+ new tab' 'render should include new tab action row'
  assert_contains "$content" '[1] alpha' 'render should mark alpha as active on window 1'

  assert_contains "$(cat "$map")" '|session|' 'map file should include session rows'
  assert_contains "$(cat "$map")" '|window|' 'map file should include window rows'
  assert_contains "$(cat "$map")" '|action|new_window|' 'map file should include new window action'
}

test_active_tab_updates_on_switch() {
  echo 'test: active tab marker follows current window'
  local sid1 sid2 out1 out2 text1 text2

  run_tmux select-window -t "$SESSION":1
  sync_sidebar_state
  sid1="$(sidebar_pane_for_window "$SESSION":1)"
  out1="$(render_sidebar_once "$sid1")"
  text1="$(strip_ansi < "$out1")"
  assert_contains "$text1" '[1] alpha' 'window 1 render should highlight alpha'

  run_tmux select-window -t "$SESSION":2
  sync_sidebar_state
  wait_for 5 window_has_sidebar "$SESSION":2 || { echo 'FAIL: sidebar did not appear for window 2' >&2; exit 1; }
  sid2="$(sidebar_pane_for_window "$SESSION":2)"
  out2="$(render_sidebar_once "$sid2")"
  text2="$(strip_ansi < "$out2")"
  assert_contains "$text2" '[2] beta' 'window 2 render should highlight beta'
}

test_clicking_sidebar_switches_windows() {
  echo 'test: clicking sidebar switches windows'
  local sid map row mouse_y
  run_tmux select-window -t "$SESSION":1
  sync_sidebar_state
  sid="$(sidebar_pane_for_window "$SESSION":1)"
  map="$(sidebar_map_file "$sid")"
  render_sidebar_once "$sid" >/dev/null

  row="$(awk -F'|' '$2 == "window" { print $1 }' "$map" | sed -n '2p')"
  [ -n "$row" ] || { echo 'FAIL: could not find second window row' >&2; exit 1; }
  mouse_y=$((row - 1))

  env HOME="$TEST_HOME" TMUX="$TMUX_ENV" bash "$TEST_HOME/.tmux/sidebar-click.sh" "$sid" "$mouse_y"

  wait_for 5 active_window_is 2 || { echo 'FAIL: clicking sidebar should activate window 2' >&2; exit 1; }
}

test_clicking_new_tab_action_creates_window() {
  echo 'test: clicking new tab action creates window'
  local sid map row mouse_y before_count
  run_tmux select-window -t "$SESSION":1
  sync_sidebar_state
  sid="$(sidebar_pane_for_window "$SESSION":1)"
  map="$(sidebar_map_file "$sid")"
  render_sidebar_once "$sid" >/dev/null
  before_count="$(run_tmux list-windows -t "$SESSION" | wc -l | tr -d ' ')"

  row="$(awk -F'|' '$2 == "action" && $3 == "new_window" { print $1; exit }' "$map")"
  [ -n "$row" ] || { echo 'FAIL: new window action row missing' >&2; exit 1; }
  mouse_y=$((row - 1))

  env HOME="$TEST_HOME" TMUX="$TMUX_ENV" bash "$TEST_HOME/.tmux/sidebar-click.sh" "$sid" "$mouse_y"

  wait_for 5 window_count_gt "$before_count" || { echo 'FAIL: clicking new tab action should create a window' >&2; exit 1; }
}

setup_server
test_sidebar_render_has_arc_sections
test_active_tab_updates_on_switch
test_clicking_sidebar_switches_windows
test_clicking_new_tab_action_creates_window

echo 'PASS: sidebar tests passed'
