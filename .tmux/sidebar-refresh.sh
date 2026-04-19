#!/usr/bin/env bash

set -eu

state_dir="$HOME/.tmux"
token_file="$state_dir/sidebar-refresh.token"
mkdir -p "$state_dir"

printf '%s\n' "$(date +%s%N 2>/dev/null || python3 - <<'PY'
import time
print(int(time.time() * 1_000_000_000))
PY
)" > "$token_file"
