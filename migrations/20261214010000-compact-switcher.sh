#!/usr/bin/env bash
# Add preview settings to the old bindings-only block without replacing
# personal bindings, custom preview settings or the rest of the layout.
set -euo pipefail
file="$HOME/.config/niri/takumi/defaults.kdl"
[[ -f "$file" && ! -L "$file" ]] || exit 0
tmp=$(mktemp "$file.XXXXXX")
trap 'rm -f "$tmp"' EXIT
awk '
  /^recent-windows \{$/ { inside=1; start=NR }
  inside && /^    binds \{$/ && NR == start + 1 { insert=NR }
  inside && /^    (previews|highlight|open-delay-ms)[[:space:]]/ { custom=1 }
  /^}$/ { inside=0 }
  { lines[NR]=$0 }
  END {
    if (!insert || custom || inside) exit
    for (i=1; i<=NR; i++) {
      if (i == insert) {
        print "    // Keep a tap invisible. A hold shows a compact row of live previews."
        print "    open-delay-ms 120"
        print "    highlight {"
        print "        padding 10"
        print "        corner-radius 14"
        print "    }"
        print "    previews {"
        print "        max-height 180"
        print "        max-scale 0.24"
        print "    }"
      }
      print lines[i]
    }
  }
' "$file" > "$tmp"
if [[ -s "$tmp" ]]; then
  cp -p "$file" "$file.bak-$(date +%Y%m%d%H%M%S)"
  mv "$tmp" "$file"
fi
