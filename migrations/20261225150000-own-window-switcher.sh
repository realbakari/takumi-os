#!/usr/bin/env bash
# Migration: Super+Tab and Alt+Tab open Takumi's own switcher (docs/the-strip.md, "Switching windows") instead of the
# one built into niri. A switcher whose keys you changed stays as you made it, and so does any key you took.
set -euo pipefail
f="$HOME/.config/niri/takumi/defaults.kdl"
[[ -f "$f" && ! -L "$f" ]] || exit 0
grep -q 'takumi-switch-key' "$f" && exit 0
src=""
for d in "$(dirname "$(readlink -f "$0")")/../config/niri/takumi" /usr/share/takumi/config/niri/takumi; do
  [[ -f "$d/defaults.kdl" ]] && { src="$d/defaults.kdl"; break; }
done
[[ -n "$src" ]] || exit 0
# Takumi's own block, whatever its preview sizes: the eight keys it came with and no other.
old=$(sed -n '/^recent-windows {$/,/^}$/p' "$f" | grep -E '^ *(Mod|Alt)\+' | tr -s ' ' || true)
want=$(for m in Mod Alt; do printf ' %s\n' "$m+Tab { next-window; }" "$m+Shift+Tab { previous-window; }" \
  "$m+grave { next-window filter=\"app-id\"; }" "$m+Shift+grave { previous-window filter=\"app-id\"; }"; done)
[[ "$old" == "$want" ]] && grep -q '^binds {$' "$f" || exit 0
new=$(mktemp "$f.XXXXXX"); add=$(mktemp "$f.XXXXXX"); trap 'rm -f "$new" "$add"' EXIT
while IFS= read -r line; do
  if [[ "$line" == *takumi-switch-key* ]]; then
    key=${line#"${line%%[! ]*}"}; key=${key%% *}
    taken=$(sed -E 's/^ *Super\+/    Mod+/; s/^ +/    /' "$f" | grep -cF "    $key " || true)
    # Once is the switcher's own, inside the block that goes.
    (( taken <= 1 )) || { echo "takumi: kept your own bind for $key" >&2; continue; }
  fi
  printf '%s\n' "$line"
done < <(sed -n '/^    \/\/ Switching windows: /,/^    Alt+Shift+grave /p' "$src") > "$add"
[[ -s "$add" ]] || exit 0
awk -v add="$add" '
  /^\/\/ Super\+Tab \(or Alt\+Tab\) goes back/ || /^\/\/ choose among the recent ones/ { next }
  /^recent-windows \{$/ {
    print "// Super+Tab is Takumi'"'"'s own switcher (binds below, shell/Core/Switcher.qml, docs/the-strip.md), so niri'"'"'s is off."
    print "recent-windows { off; }"; skip = 1; next }
  skip { if (/^}$/) skip = 0; next }
  { print }
  /^binds \{$/ { while ((getline l < add) > 0) print l }' "$f" > "$new"
cp -p "$f" "$f.bak-$(date +%Y%m%d%H%M%S)"
cat "$new" > "$f"
