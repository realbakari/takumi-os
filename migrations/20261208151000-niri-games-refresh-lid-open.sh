#!/usr/bin/env bash
# Migration: niri's defaults gain the games' rule, which lets a screen that can vary its refresh rate do so while a
# game is on it (docs/gaming.md), and the screens waking when the lid opens (docs/power.md). defaults.kdl is
# refreshed (the old one kept beside it), then each screen that can vary its rate is marked on-demand in
# outputs.kdl (takumi display vrr), which only does anything inside a session.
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
if command -v takumi >/dev/null && [[ -n "${NIRI_SOCKET:-}" ]]; then takumi display vrr >/dev/null 2>&1 || true; fi
