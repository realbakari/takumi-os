#!/usr/bin/env bash
# Migration: one Terminal among the apps. An earlier one (20261109100000-plain-app-names.sh) named foot "Terminal"
# in this home; Takumi has its own now, and foot stays only as the spare it opens when its own cannot. The entry is
# hidden, not removed: a choice of foot as your terminal still works. One you changed yourself is left alone.
set -euo pipefail
f="${XDG_DATA_HOME:-$HOME/.local/share}/applications/foot.desktop"
if [[ -f "$f" ]] && grep -qx 'Comment=Type commands; nothing everyday needs it' "$f" && ! grep -q '^NoDisplay=' "$f"; then
  printf 'NoDisplay=true\n' >> "$f"
fi
