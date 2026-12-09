#!/usr/bin/env bash
# Migration: niri's defaults gain the drop-down terminal's rule and key (takumi window drop), see-through.kdl
# (takumi window see-through) and the keys for the next picture on the sky (takumi theme sky). defaults.kdl is
# refreshed, the old one kept beside it.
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
