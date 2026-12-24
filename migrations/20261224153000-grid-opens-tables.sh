#!/usr/bin/env bash
# Only the old single Calc default is stock. Preserve explicit TSV choices,
# fallback lists, duplicate defaults, unrelated associations and linked files.
set -euo pipefail
config=${XDG_CONFIG_HOME:-$HOME/.config}
legacy=${XDG_DATA_HOME:-$HOME/.local/share}/applications
file="$config/mimeapps.list"
[[ -f "$file" && ! -L "$file" ]] || exit 0
tables() {
  awk '/^[[:space:]]*\[/ { defaults = ($0 ~ /^[[:space:]]*\[Default Applications\][[:space:]]*$/) }
    defaults && /^[[:space:]]*text\/(csv|tab-separated-values)[[:space:]]*=/ { print }' "$1"
}
old=$(tables "$file")
[[ "$old" == "text/csv=libreoffice-calc.desktop" ]] || exit 0
for other in "$config"/{takumi-,niri-}mimeapps.list "$legacy"/{takumi-,niri-,}mimeapps.list; do
  [[ -f "$other" ]] || continue
  chosen=$(tables "$other")
  [[ -z "$chosen" ]] || exit 0
done

tmp=$(mktemp "$file.XXXXXX")
trap 'rm -f "$tmp"' EXIT
awk '
  /^[[:space:]]*\[/ { defaults = ($0 ~ /^[[:space:]]*\[Default Applications\][[:space:]]*$/) }
  defaults && $0 == "text/csv=libreoffice-calc.desktop" {
    print "text/csv=takumi-grid.desktop"
    print "text/tab-separated-values=takumi-grid.desktop"
    next
  }
  { print }
' "$file" > "$tmp"
cp -p "$file" "$file.bak-grid-$(date +%Y%m%d%H%M%S)"
mv "$tmp" "$file"
