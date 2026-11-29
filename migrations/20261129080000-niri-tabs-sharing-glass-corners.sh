#!/usr/bin/env bash
# Migration: the window settings that came with tabs, screen sharing, glass, hot corners, named workspaces,
# apps that open on one, a tablet's screen and Takumi's own window motion (docs/the-strip.md, docs/sharing.md,
# docs/look.md). defaults.kdl is refreshed (the old one kept beside it) and the theme is drawn again, so the
# tab strip's colours, the red edge of a shared window and the glass file are there.
set -euo pipefail

f="$HOME/.config/niri/takumi/defaults.kdl"
src=""
for d in /usr/share/takumi/config/niri/takumi "$(dirname "$(readlink -f "$0")")/../config/niri/takumi"; do
  [[ -f "$d/defaults.kdl" ]] && { src="$d/defaults.kdl"; break; }
done
if [[ -n "$src" && -f "$f" ]] && ! cmp -s "$src" "$f"; then
  cp "$f" "$f.bak-$(date +%Y%m%d%H%M%S)"
  cp "$src" "$f"
fi

if command -v takumi >/dev/null; then
  theme=$(head -n 1 "$HOME/.config/takumi/theme" 2>/dev/null || echo ion)
  takumi theme render "$theme" "$(takumi phase current 2>/dev/null || echo day)" >/dev/null 2>&1 || true
  takumi theme apply >/dev/null 2>&1 || true
fi
