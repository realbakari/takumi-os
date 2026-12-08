#!/usr/bin/env bash
# Migration: Takumi's own Files (shell/apps/files.qml, docs/files.md) opens folders and Super+E. A home whose
# file manager is still the one Takumi chose before, GNOME Files, gets Files; one where you chose another keeps
# it. takumi app default files can choose another.
set -euo pipefail
f="${XDG_CONFIG_HOME:-$HOME/.config}/mimeapps.list"
[[ -f "$f" ]] || exit 0
grep -qx 'inode/directory=org.gnome.Nautilus.desktop' "$f" || exit 0
cp "$f" "$f.bak-$(date +%Y%m%d%H%M%S)"
sed 's|^inode/directory=org\.gnome\.Nautilus\.desktop$|inode/directory=takumi-files.desktop|' "$f" > "$f.takumi" && mv -f "$f.takumi" "$f"
