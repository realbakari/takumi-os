#!/usr/bin/env bash
# Only replace the shipped Core actions. Keep custom chords, titles and other actions.
set -euo pipefail
file="$HOME/.config/niri/takumi/defaults.kdl"
[[ -f "$file" && ! -L "$file" ]] || exit 0
tmp=$(mktemp "$file.XXXXXX")
trap 'rm -f "$tmp"' EXIT
awk '
  /^(    Mod\+(I|K|Shift\+Slash|Shift\+O|Period|Semicolon|Ctrl\+Space))[ {]/ {
    panel=""
    if (/\{ spawn "qs" "-c" "takumi" "ipc" "call" "core" "(quick|keys|spaces)"; \}$/) {
      panel=$(NF-1)
      gsub(/[";]/, "", panel)
    } else if (/\{ spawn "qs" "-c" "takumi" "ipc" "call" "core" "search" ":"; \}$/) panel="emoji"
    if (panel != "") {
      sub(/\{ spawn "qs" .*/, "")
      if ($0 !~ / repeat=/) sub(/^[ ]+[^ ]+/, "& repeat=false")
      print $0 "{ spawn-sh \"date +%s%3N:" panel " >> \\\"$XDG_RUNTIME_DIR/takumi-core-key\\\"\"; }"
      next
    }
  }
  { print }
' "$file" > "$tmp"
if [[ -s "$tmp" ]] && ! cmp -s "$file" "$tmp"; then
  cp -p "$file" "$file.bak-panels-$(date +%Y%m%d%H%M%S)"
  mv "$tmp" "$file"
fi
