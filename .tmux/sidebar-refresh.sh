#!/usr/bin/env bash

set -eu

state_dir="$HOME/.tmux"
token_file="$state_dir/sidebar-refresh.token"
mkdir -p "$state_dir"

token="$(date +%s%N 2>/dev/null || python3 - <<'PY'
import time
print(int(time.time() * 1_000_000_000))
PY
)"
printf '%s\n' "$token" > "$token_file"

tmux refresh-client >/dev/null 2>&1 || true
