#!/usr/bin/env bash
# Migration: niri's defaults bind Super+Alt+Space to Hands (takumi hands: starts it, or stops it when it is on)
# and include hands.kdl, where takumi hands start puts the Esc-twice bind while Hands is on (docs/hands.md).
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
