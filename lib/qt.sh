#!/usr/bin/env bash
# Qt apps in the theme: the colours, fonts and icons of every Qt 5 and Qt 6 app, and KDE apps' own colours.
# Sourced by commands/theme/apply, lib/font.sh and a migration; runs on bash 3.2. See docs/look.md.
#
# niri starts apps with QT_QPA_PLATFORMTHEME=qt6ct, so a Qt 6 app loads qt6ct's platform theme and a Qt 5
# app qt5ct's (each answers to both names). Each reads its own settings file, ~/.config/qt6ct/qt6ct.conf and
# ~/.config/qt5ct/qt5ct.conf: [Appearance] names a colour scheme, the icon theme and the file chooser, [Fonts]
# the two families (https://www.opencode.net/trialuser/qt6ct, https://qt5ct.sourceforge.io/). The colour
# scheme is the look's qt6ct.conf, linked as colors/takumi.conf beside each. A running app watches its
# settings folder and reads everything again three seconds after a file there is added, replaced or removed,
# so writing the settings file anew is what tells open apps the theme changed.

qt_lib_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
declare -F font_ui >/dev/null || . "$qt_lib_dir/font.sh"
qt_look="$HOME/.local/state/takumi/look"
# The settings file's first line while it is Takumi's. qt6ct writes the file again without it when you change
# a setting there, and from then on it is yours: Takumi leaves it alone and only the colours keep following.
qt_mark="; Takumi's: takumi theme apply writes this file at every theme and phase change (docs/look.md)."

# qt_icon_theme: the icon theme GTK uses (Takumi unless you chose another).
qt_icon_theme() {
  local i=""
  command -v gsettings >/dev/null && i=$(gsettings get org.gnome.desktop.interface icon-theme 2>/dev/null | tr -d "'" || true)
  printf '%s' "${i:-Takumi}"
}

# qt_settings <colour scheme> <icon theme> <ui family> <mono family> <points>: Takumi's qt5ct/qt6ct settings.
# Fusion is the style both carry; the file chooser is the portal's, the same one GTK apps open.
qt_settings() {
  printf '%s\n' "$qt_mark"
  printf '[Appearance]\ncolor_scheme_path=%s\ncustom_palette=true\nicon_theme=%s\nstandard_dialogs=xdgdesktopportal\nstyle=Fusion\n\n' "$1" "$2"
  printf '[Fonts]\nfixed="%s,%s"\ngeneral="%s,%s"\n' "$4" "$5" "$3" "$5"
}

# qt_kdeglobals <rendered kdeglobals> <icon theme>: the theme's colour groups and icon theme into
# ~/.config/kdeglobals, every other group there kept as it was.
qt_kdeglobals() {
  local src=$1 icons=$2 f="$HOME/.config/kdeglobals" kept=""
  [[ -f "$src" ]] || return 0
  mkdir -p "${f%/*}"
  # Yours: every group but the colours, the window titles' and the icons', without blank lines at its end.
  [[ -f "$f" ]] && kept=$(awk '/^\[/ { skip = ($0 ~ /^\[(Colors:[^]]*|WM|Icons)\]/) } !skip' "$f")
  {
    [[ -n "$kept" ]] && printf '%s\n\n' "$kept"
    grep -v '^#' "$src"
    printf '\n[Icons]\nTheme=%s\n' "$icons"
  } > "$f.takumi.tmp"
  if cmp -s "$f.takumi.tmp" "$f"; then rm -f "$f.takumi.tmp"
  elif [[ -L "$f" ]]; then cat "$f.takumi.tmp" > "$f"; rm -f "$f.takumi.tmp"
  else mv -f "$f.takumi.tmp" "$f"; fi
}

# qt_apply [look folder]: link the colour scheme for qt5ct and qt6ct, write their settings while they are
# Takumi's (or nudge the folder when they are yours, so open apps still read the new colours), and put the
# theme into kdeglobals. Run at every theme and phase change, and when the fonts change.
qt_apply() {
  local look=${1:-$qt_look} icons ui mono pt v dir conf
  [[ -f "$look/qt6ct.conf" ]] || return 0
  icons=$(qt_icon_theme)
  ui=$(font_ui); mono=$(font_mono); pt=$(font_points "$(font_size)")
  for v in qt5ct qt6ct; do
    dir="$HOME/.config/$v"; conf="$dir/$v.conf"
    mkdir -p "$dir/colors"
    ln -sfn "$look/qt6ct.conf" "$dir/colors/takumi.conf"
    if [[ ! -e "$conf" ]] || [[ "$(head -n 1 "$conf")" == "$qt_mark" ]]; then
      qt_settings "$dir/colors/takumi.conf" "$icons" "$ui" "$mono" "$pt" > "$conf.tmp"
      mv -f "$conf.tmp" "$conf"
    else
      : > "$dir/.takumi-nudge"; rm -f "$dir/.takumi-nudge"
    fi
  done
  qt_kdeglobals "$look/kdeglobals" "$icons"
}
