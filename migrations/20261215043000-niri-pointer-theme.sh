#!/usr/bin/env bash
# Migration: niri draws the pointer as Breeze (breeze-cursors), as GTK apps already do, instead of falling back
# to X11's old hand over the Core and Takumi's own windows (docs/accessibility.md). defaults.kdl is refreshed,
# the old one kept beside it; a bigger pointer chosen before keeps its size and gains the theme. It counts from
# the next login.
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
a="$HOME/.config/niri/takumi/accessibility.kdl"
if [[ -f "$a" ]]; then
  sed -i 's/^cursor { xcursor-size \([0-9][0-9]*\); }$/cursor { xcursor-theme "breeze_cursors"; xcursor-size \1; }/' "$a"
fi
