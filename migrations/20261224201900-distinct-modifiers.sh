#!/usr/bin/env bash
# The VM maps Mod to Alt. Keep shortcuts that need two modifiers distinct
# from Alt alone. Match the shipped action as well as its shortcut.
set -euo pipefail
file="$HOME/.config/niri/takumi/defaults.kdl"
[[ -f "$file" && ! -L "$file" ]] || exit 0
src="$(dirname "$(readlink -f "$0")")/../config/niri/takumi/defaults.kdl"
[[ -f "$src" ]] || src=/usr/share/takumi/config/niri/takumi/defaults.kdl
tmp=$(mktemp "$file.XXXXXX")
trap 'rm -f "$tmp"' EXIT
awk '
  NR == FNR {
    if ($1 ~ /^Super[+]Alt[+]/) {
      new = $0
      sub(/^    Super[+]/, "    Mod+")
      replace[$0] = new
    }
    next
  }
  { print (($0 in replace) ? replace[$0] : $0) }
' "$src" "$file" > "$tmp"
if [[ -s "$tmp" ]] && ! cmp -s "$file" "$tmp"; then
  cp -p "$file" "$file.bak-modifiers-$(date +%Y%m%d%H%M%S)"
  mv "$tmp" "$file"
fi
