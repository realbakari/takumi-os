#!/usr/bin/env bash
# Migration: GNOME Files is out of sight. Takumi's Files (docs/files.md) does what it did; nautilus stays
# installed only because xdg-desktop-portal-gnome needs it to draw the open and save dialogs, which it reaches
# over D-Bus, not through its app entry. Hiding is your own copy of the entry with Hidden=true, which the
# desktop entry specification says wins; one you wrote yourself is left alone. Removing the file shows it again.
set -euo pipefail
d="${XDG_DATA_HOME:-$HOME/.local/share}/applications"
f="$d/org.gnome.Nautilus.desktop"
[[ -e "$f" ]] && exit 0
mkdir -p "$d"
printf '[Desktop Entry]\nType=Application\nName=GNOME Files\nHidden=true\n' > "$f"
