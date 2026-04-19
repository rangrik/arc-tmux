# tmux-config

Personal tmux config with a persistent clickable sidebar.

## What is in this repo

- `.tmux.conf`
- `.tmux/sidebar-*.sh` custom sidebar scripts
- plugin declarations in `.tmux.conf`
- bootstrap script: `setup.sh`

This repo does **not** vendor tmux plugins. Plugins are installed through TPM.

## Requirements

- `tmux` 3.3+
- `git`
- Nerd Font

## Install on a new machine

Clone the repo anywhere you like, for example:

```bash
git clone <your-repo-url> ~/tools/tmux-config
cd ~/tools/tmux-config
./setup.sh
```

By default, `setup.sh` creates symlinks:

- `~/.tmux.conf -> <repo>/.tmux.conf`
- `~/.tmux -> <repo>/.tmux`

If you prefer plain copies instead of symlinks:

```bash
./setup.sh --copy
```

The script will:

1. back up existing `~/.tmux.conf` and `~/.tmux`
2. install this config into your home directory
3. clone TPM into `~/.tmux/plugins/tpm` if needed

## Install tmux plugins

After running setup:

1. start tmux
2. press `Ctrl-s` then `Shift-I`

That tells TPM to download the plugins listed in `.tmux.conf`.

## Useful keys in this config

This config is intentionally more visual than shortcut-heavy:
- use the left sidebar to click sessions and tabs
- press `Ctrl-s` then `?` for the built-in help popup
- press `Ctrl-s` then `Space` for the common actions menu

Core keys:
- prefix: `Ctrl-s`
- reload config: `Ctrl-s` then `r`
- actions menu: `Ctrl-s` then `Space`
- full help: `Ctrl-s` then `?`
- new tab/window: `Ctrl-s` then `c`
- split right: `Ctrl-s` then `|`
- split down: `Ctrl-s` then `-`
- move between panes: `Ctrl-s` then arrow keys
- sessions popup: `Ctrl-s` then `S`
- rename current tab: `Ctrl-s` then `,`
- rename current session: `Ctrl-s` then `R`
- close current pane: `Ctrl-s` then `x`
- close current tab: `Ctrl-s` then `&`

## Tests

A small automated sidebar regression suite is included:

```bash
./tests/sidebar-tests.sh
```

It validates:
- Arc-style sidebar sections render correctly
- map-file generation for clickable sidebar rows
- active tab markers update when switching windows
- clicking sidebar rows switches windows correctly
- clicking the sidebar new-tab action creates a new window

## Notes

- `.tmux/plugins/` is intentionally ignored by git
- `.tmux/sidebar-map-*` is generated at runtime and ignored by git
