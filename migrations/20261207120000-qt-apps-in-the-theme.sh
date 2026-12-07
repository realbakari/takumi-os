#!/usr/bin/env bash
# Migration: Qt and KDE apps wear the theme (docs/look.md). niri now starts apps with
# QT_QPA_PLATFORMTHEME=qt6ct, so Takumi's defaults.kdl is put back from the new one (the copy it replaces is
# kept beside it), and the look is drawn again, which renders Qt's colours and KDE's and writes qt6ct's and
# qt5ct's settings (lib/qt.sh). Apps started after the next login take them.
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
  takumi phase tick --force >/dev/null 2>&1 || true
fi
