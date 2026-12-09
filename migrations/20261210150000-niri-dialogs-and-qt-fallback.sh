#!/usr/bin/env bash
# Migration: niri's defaults gain floating Open/Save dialogs, a floating browser screen-share strip, and
# XWayland fallback for Qt apps (QT_QPA_PLATFORM="wayland;xcb"). defaults.kdl is refreshed, the old one kept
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
