#!/usr/bin/env bash
# Migration: give folders a default in older homes and catch lists with
# the previous default first, including desktop-specific overrides.
set -euo pipefail
. "$(dirname "$(readlink -f "$0")")/../lib/files.sh"
config=${XDG_CONFIG_HOME:-$HOME/.config}
mkdir -p "$config"
tmp=""
trap '[[ -z "$tmp" ]] || rm -f "$tmp"' EXIT
for file in "$config"/{takumi-,niri-,}mimeapps.list; do
  [[ ! -L "$file" ]] || continue
  choice=$(files_folder_choice "$file")
  if [[ -z "$choice" ]]; then
    # Only add to the generic file, and never mask a choice in the
    # older applications/ location.
    [[ "$file" == "$config/mimeapps.list" ]] && files_takumi_is_default || continue
  elif ! files_old_default "$choice"; then
    continue
  fi

  source_file=$file
  [[ -f "$file" ]] || source_file=/dev/null
  tmp=$(mktemp "$file.XXXXXX")
  awk '
    function add() { print "inode/directory=takumi-files.desktop"; written = 1 }
    /^[[:space:]]*\[/ {
      if (defaults && !written) add()
      defaults = ($0 ~ /^[[:space:]]*\[Default Applications\][[:space:]]*$/)
    }
    defaults && /^[[:space:]]*inode\/directory[[:space:]]*=/ {
      if ($0 ~ /=[[:space:]]*;?[[:space:]]*$/) { add(); next }
      sub(/org\.gnome\.Nautilus\.desktop/, "takumi-files.desktop")
      written = 1
    }
    { print }
    END {
      if (!written) {
        if (!defaults) print "[Default Applications]"
        add()
      }
    }
  ' "$source_file" > "$tmp"
  if [[ -f "$file" ]]; then cp -p "$file" "$file.bak-$(date +%Y%m%d%H%M%S)-folders"; fi
  mv "$tmp" "$file"
  tmp=""
done
