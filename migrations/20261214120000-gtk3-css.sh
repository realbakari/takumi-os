#!/usr/bin/env bash
# Migration: GTK 3 reads its own copy of the look, gtk-3.css, without the rules only GTK 4 can read; with them
# every GTK 3 app (Firefox) printed "Theme parsing error: gtk.css:32" into the terminal it started from. Only a
# file that is still Takumi's one import line is changed. See docs/phase-themes.md.
set -euo pipefail
f="$HOME/.config/gtk-3.0/gtk.css"
[[ -f "$f" && ! -L "$f" ]] || exit 0
[[ "$(grep -v '^[[:space:]]*$' "$f")" == '@import url("../../.local/state/takumi/look/gtk.css");' ]] || exit 0
printf '%s\n' '@import url("../../.local/state/takumi/look/gtk-3.css");' > "$f"
takumi phase tick --force >/dev/null 2>&1 || true
exit 0
