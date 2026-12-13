#!/usr/bin/env bash
# Change only the old shipped header preference beside the overview.
set -euo pipefail
file="$HOME/.config/niri/takumi/defaults.kdl"
[[ -f "$file" && ! -L "$file" ]] || exit 0
grep -qx 'prefer-no-csd' "$file" || exit 0
tmp=$(mktemp "$file.XXXXXX")
trap 'rm -f "$tmp"' EXIT
awk '
  pending {
    if ($0 == "overview {") print "// Let applications retain their own header controls."
    else print "prefer-no-csd"
    pending=0
  }
  /^prefer-no-csd$/ { pending=1; next }
  { print }
  END { if (pending) print "prefer-no-csd" }
' "$file" > "$tmp"
if ! cmp -s "$tmp" "$file"; then
  cp -p "$file" "$file.bak-headers-$(date +%Y%m%d%H%M%S)"
  mv "$tmp" "$file"
fi
