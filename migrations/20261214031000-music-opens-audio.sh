#!/usr/bin/env bash
# Replace the original four audio defaults as a unit. A changed or added
# audio preference, a fallback list or a linked config belongs to the user.
set -euo pipefail
file="${XDG_CONFIG_HOME:-$HOME/.config}/mimeapps.list"
[[ -f "$file" && ! -L "$file" ]] || exit 0
old=$(awk '/^\[/ { defaults = ($0 == "[Default Applications]") }
  defaults && /^audio\// { print }' "$file")
stock=$(printf '%s=io.github.celluloid_player.Celluloid.desktop\n' audio/mpeg audio/flac audio/ogg audio/x-wav)
[[ "$old" == "$stock" ]] || exit 0

config="$(dirname "$0")/../config/mimeapps.list"
new=$(grep '^audio/.*=takumi-music\.desktop$' "$config")
tmp=$(mktemp "$file.XXXXXX")
trap 'rm -f "$tmp"' EXIT
NEW_AUDIO="$new" awk '
  /^\[/ { defaults = ($0 == "[Default Applications]") }
  defaults && /^audio\// { if (!inserted++) print ENVIRON["NEW_AUDIO"]; next }
  { print }
' "$file" > "$tmp"
cp -p "$file" "$file.bak-music-$(date +%Y%m%d%H%M%S)"
mv "$tmp" "$file"
