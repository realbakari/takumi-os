#!/usr/bin/env bash
# Migration: a terminal's title says what runs in it, so the window switcher tells terminals apart
# (docs/the-strip.md). ~/.bashrc, and ~/.zshrc when zsh is in use, read Takumi's title file; fish names its
# windows this way already. One marked line each, added once.
set -euo pipefail
mark="# takumi: terminal titles"
add() {  # <start file> <title file>
  [[ -f "$1" ]] && grep -qF "$mark" "$1" && return 0
  printf '[ -r %s ] && . %s  %s\n' "$2" "$2" "$mark" >> "$1"
}
add "$HOME/.bashrc" /usr/share/takumi/default/shell/title.bash
if [[ -f "$HOME/.zshrc" || "${SHELL:-}" == */zsh ]]; then add "$HOME/.zshrc" /usr/share/takumi/default/shell/title.zsh; fi
