#!/usr/bin/env bash
# Migration: Arabic in Takumi's windows is drawn in Noto Sans Arabic, not in a Nastaliq face twice as tall as its
# row. Homes made before this get the rule new ones start with (config/fontconfig/conf.d/61-takumi-arabic.conf), and
# the fonts file of a home that chose its own face is written again with the same rule. See docs/look.md.
set -euo pipefail
here=$(dirname "$(readlink -f "$0")")
src=""; for d in "$here/../config" /usr/share/takumi/config; do [[ -f "$d/fontconfig/conf.d/61-takumi-arabic.conf" ]] && { src=$d; break; }; done
[[ -n "$src" ]] || exit 0
to="$HOME/.config/fontconfig/conf.d/61-takumi-arabic.conf"
[[ -e "$to" ]] || { mkdir -p "${to%/*}"; cp "$src/fontconfig/conf.d/61-takumi-arabic.conf" "$to"; }
if [[ -e "$HOME/.config/fontconfig/conf.d/60-takumi-fonts.conf" && -f "$HOME/.config/takumi/theme" ]] && command -v takumi >/dev/null; then
  takumi theme render "$(head -n 1 "$HOME/.config/takumi/theme")" "$(takumi phase current 2>/dev/null || echo day)" >/dev/null 2>&1 || true
fi
