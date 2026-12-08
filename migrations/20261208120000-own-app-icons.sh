#!/usr/bin/env bash
# Migration: every other maker's app keeps its own icon, on Takumi's plate, and only Takumi's own apps wear
# icons Takumi drew (docs/look.md, "Takumi's app icons"). "Show apps' own icons" (takumi switch icons) is gone
# with the drawn faces it hid, so its choice is dropped, and the look is drawn again, which rebuilds the
# icon theme (lib/theme.sh, theme_folders) without the old faces.
set -euo pipefail
rm -f "$HOME/.config/takumi/own-icons"
if command -v takumi >/dev/null; then
  takumi theme apply >/dev/null 2>&1 || true
fi
