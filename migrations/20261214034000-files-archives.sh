#!/usr/bin/env bash
# Fill unclaimed archive types only. Preserve explicit choices in both
# the current configuration and the older per-user applications list.
set -euo pipefail
file="${XDG_CONFIG_HOME:-$HOME/.config}/mimeapps.list"
legacy="${XDG_DATA_HOME:-$HOME/.local/share}/applications/mimeapps.list"
[[ -f "$file" && ! -L "$file" ]] || exit 0
[[ -f "$legacy" ]] || legacy=/dev/null
seed="$(dirname "$(readlink -f "$0")")/../config/mimeapps.list"
tmp=$(mktemp "$file.XXXXXX")
trap 'rm -f "$tmp"' EXIT
awk '
  FILENAME == ARGV[1] {
    if (/^application\/.*=takumi-files\.desktop$/) { split($0, pair, "="); types[++n] = pair[1] }
    next
  }
  /^[[:space:]]*\[/ { defaults = ($0 ~ /^[[:space:]]*\[Default Applications\][[:space:]]*$/) }
  defaults && /=/ { split($0, pair, "="); gsub(/[[:space:]]/, "", pair[1]); taken[pair[1]] = 1 }
  FILENAME == ARGV[3] { lines[++count] = $0; if (defaults && !header) header = count }
  END {
    for (i = 1; i <= count; i++) {
      print lines[i]
      if (i == header) for (j = 1; j <= n; j++) if (!taken[types[j]]) print types[j] "=takumi-files.desktop"
    }
  }
' "$seed" "$legacy" "$file" > "$tmp"
if ! cmp -s "$tmp" "$file"; then mv "$tmp" "$file"; fi
