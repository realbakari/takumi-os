#!/usr/bin/env bash
# Add the native Files chooser to the existing floating dialog rule only.
set -euo pipefail
file="$HOME/.config/niri/takumi/defaults.kdl"
[[ -f "$file" && ! -L "$file" ]] || exit 0
if grep -qF 'Choose in Files' "$file"; then exit 0; fi
tmp=$(mktemp "$file.XXXXXX")
trap 'rm -f "$tmp"' EXIT
awk '
    /match app-id=.*xdg-desktop-portal-gtk.*Nautilus.*title=/ {
        print "    match app-id=r#\"^org\\.quickshell$\"# title=r#\"^Choose in Files$\"#"
    }
    { print }
' "$file" > "$tmp"
if ! cmp -s "$tmp" "$file"; then mv "$tmp" "$file"; fi
