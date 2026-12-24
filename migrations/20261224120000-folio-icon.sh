#!/usr/bin/env bash
# Migration: draw Folio in the existing home's icon theme without changing its selection.
set -euo pipefail
icons="$HOME/.local/share/icons/Takumi"
if [[ -d "$icons" && ! -f "$icons/scalable/apps/takumi-bible.svg" ]] && command -v takumi >/dev/null; then
  takumi theme apply >/dev/null
fi
