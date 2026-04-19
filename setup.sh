#!/usr/bin/env bash

set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MODE="symlink"

usage() {
  cat <<'EOF'
Usage: ./setup.sh [--copy]

Installs this tmux config into your home directory.

Options:
  --copy      Copy files instead of creating symlinks
  -h, --help  Show this help
EOF
}

while [ $# -gt 0 ]; do
  case "$1" in
    --copy)
      MODE="copy"
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "Unknown option: $1" >&2
      usage >&2
      exit 1
      ;;
  esac
  shift
done

backup_if_exists() {
  local path="$1"
  if [ -e "$path" ] || [ -L "$path" ]; then
    local backup="${path}.bak.$(date +%Y%m%d-%H%M%S)"
    mv "$path" "$backup"
    echo "Backed up $path -> $backup"
  fi
}

backup_if_exists "$HOME/.tmux.conf"
backup_if_exists "$HOME/.tmux"

if [ "$MODE" = "copy" ]; then
  cp "$REPO_DIR/.tmux.conf" "$HOME/.tmux.conf"
  cp -R "$REPO_DIR/.tmux" "$HOME/.tmux"
  echo "Copied config to home directory"
else
  ln -s "$REPO_DIR/.tmux.conf" "$HOME/.tmux.conf"
  ln -s "$REPO_DIR/.tmux" "$HOME/.tmux"
  echo "Symlinked config into home directory"
fi

mkdir -p "$HOME/.tmux/plugins"
if [ ! -d "$HOME/.tmux/plugins/tpm/.git" ]; then
  echo "Installing TPM..."
  git clone https://github.com/tmux-plugins/tpm "$HOME/.tmux/plugins/tpm"
else
  echo "TPM already installed at $HOME/.tmux/plugins/tpm"
fi

cat <<'EOF'

Setup complete.

Next steps:
  1. Start tmux
  2. Press Ctrl-s then Shift-I   (install plugins with TPM)
  3. Reload config with Ctrl-s then r

Tip:
  Run this script with --copy if you do not want symlinks.
EOF
