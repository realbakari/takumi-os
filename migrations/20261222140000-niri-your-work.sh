#!/usr/bin/env bash
# Migration: niri's defaults show your work in the overview: four workspaces to a screen (overview { zoom }, docs/the-strip.md).
# defaults.kdl is refreshed, the old one kept beside it; niri reads it again as soon as it changes.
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
