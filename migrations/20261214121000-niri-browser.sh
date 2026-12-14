#!/usr/bin/env bash
# Migration: niri's defaults name BROWSER (takumi app browse), so a command-line tool that signs you in through
# the browser, such as gh auth login, goes on as soon as the page opens instead of when the browser closes
# (docs/apps.md). defaults.kdl is refreshed, the old one kept beside it; it counts from the next login.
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
