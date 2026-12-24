#!/usr/bin/env bash
# Update only the previous defaults. Keep personal focus settings, movement
# curves, edge gestures and all the separate per-user includes.
set -euo pipefail
file="$HOME/.config/niri/takumi/defaults.kdl"
[[ -f "$file" && ! -L "$file" ]] || exit 0
tmp=$(mktemp "$file.XXXXXX")
trap 'rm -f "$tmp"' EXIT
awk '
  { lines[NR]=$0 }
  /^    (dnd-edge-view-scroll|dnd-edge-workspace-switch)[[:space:]]/ { edges=1 }
  /^    (window-movement|window-resize)[[:space:]]/ { movement=1 }
  END {
    for (i=1; i<=NR; i++) {
      if (lines[i] == "    focus-follows-mouse max-scroll-amount=\"0%\"" && lines[i+1] == "    warp-mouse-to-focus") {
        print "    // Click to focus. Crossing the gap to a floating handle must not focus the window underneath."
        i++
      } else if (!movement && lines[i] == "    horizontal-view-movement { spring damping-ratio=1.0 stiffness=800 epsilon=0.0001; }") {
        print "    horizontal-view-movement { spring damping-ratio=1.0 stiffness=1200 epsilon=0.0001; }"
        print "    window-movement { duration-ms 140; curve \"ease-out-cubic\"; }"
        print "    window-resize { duration-ms 160; curve \"ease-out-cubic\"; }"
      } else {
        print lines[i]
        if (!edges && lines[i] == "gestures {" && lines[i+1] == "    hot-corners {") {
          print "    dnd-edge-view-scroll { trigger-width 20; delay-ms 180; max-speed 1100; }"
          print "    dnd-edge-workspace-switch { trigger-height 32; delay-ms 220; max-speed 1000; }"
        }
      }
    }
  }
' "$file" > "$tmp"
if [[ -s "$tmp" ]] && ! cmp -s "$file" "$tmp"; then
  cp -p "$file" "$file.bak-motion-$(date +%Y%m%d%H%M%S)"
  mv "$tmp" "$file"
fi
