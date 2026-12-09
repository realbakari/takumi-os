#!/usr/bin/env bash
# Migration: niri's defaults float compact utility windows (Calculator, Drop, LocalSend, Satty, Steam), keep
# Telegram from stealing focus, and add Super+Shift+P (takumi window pop) and Super+Shift+Ctrl+W
# (takumi window close-all). defaults.kdl is refreshed, the old one kept beside it.
set -euo pipefail
f="$HOME/.config/niri/takumi/defaults.kdl"
src=""
for d in "$(dirname "$(readlink -f "$0")")/../config/niri/takumi" /usr/share/takumi/config/niri/takumi; do
  [[ -f "$d/defaults.kdl" ]] && { src="$d/defaults.kdl"; break; }
done
if [[ -n "$src" && -f "$f" ]] && ! cmp -s "$src" "$f"; then
  cp "$f" "$f.bak-$(date +%Y%m%d%H%M%S)"
  cp "$src" "$f"
fi
