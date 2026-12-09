#!/usr/bin/env bash
# Migration: niri's defaults gain the space-between-windows switch (gaps.kdl, takumi window gaps) and new keys:
# Super+B and Super+E go to the app's open window (Shift for a new one), Super+0 back to the workspace before,
# Super+Shift+= and - for a window's height, Super+Ctrl+6 to 9, a workspace to the next screen, a screen's scale
# from the keyboard and brightness to its ends (guide/keys.md). defaults.kdl is refreshed, the old one kept
# beside it.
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
