#!/usr/bin/env bash
# Migration: the login screen's copy of your theme says which pictures are the theme's own (lib/theme.sh, theme_sync_greeter),
# so its face keeps off the horizon they have (docs/shell.md, "The login screen"). The copy is made again once.
set -euo pipefail
for l in "$(dirname "$(readlink -f "$0")")/../lib" /usr/share/takumi/lib; do [[ -f "$l/theme.sh" ]] && { . "$l/theme.sh"; break; }; done
declare -F theme_sync_greeter >/dev/null || exit 0
theme_sync_greeter "$(theme_current)" || true
