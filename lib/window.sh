#!/usr/bin/env bash
# Windows and workspaces: workspace names, apps that always open on one, the hot corners, and the screen a
# drawing tablet draws on. Sourced by commands/window/*, commands/keys/tablet and the Palette's windows
# provider; runs on bash 3.2. See docs/the-strip.md.
#
# What you choose is kept in two small lists of your own and rendered into files niri includes from
# defaults.kdl (optional=true, so a missing one is no error) and watches. Each file is written whole by one
# command, so it always reads the same:
#   ~/.config/takumi/workspaces  one name a line   -> workspaces.kdl  (takumi window name)
#   ~/.config/takumi/places      app-id <TAB> name -> places.kdl      (takumi window place)
#   corners.kdl  the corners that open the overview (takumi window corner)
#   overview.kdl the plain overview's size, while your work is off in it (takumi switch work)
#   tablet.kdl   the screen a drawing tablet draws on (takumi keys tablet)
#   ~/.config/takumi/see-through  one app id a line -> see-through.kdl (takumi window see-through)
# niri's own rules (its wiki, Configuration: Named Workspaces, Window Rules, Gestures, Input):
# https://github.com/niri-wm/niri/wiki

declare -F words >/dev/null || . "$(dirname "${BASH_SOURCE[0]}")/words.sh"
window_dir="$HOME/.config/niri/takumi"
window_names_kdl="$window_dir/workspaces.kdl"
window_places_kdl="$window_dir/places.kdl"
window_corners="$window_dir/corners.kdl"
window_tablet="$window_dir/tablet.kdl"
window_overview="$window_dir/overview.kdl"
window_names_list="$HOME/.config/takumi/workspaces"
window_places_list="$HOME/.config/takumi/places"
window_clear_kdl="$window_dir/see-through.kdl"
window_clear_list="$HOME/.config/takumi/see-through"
window_clear_opacity=0.88
window_corner_names="top-left top-right bottom-left bottom-right"

# window_kdl_string <text>: the text as a KDL string, its backslashes and quotes escaped.
window_kdl_string() { printf '"%s"' "$(printf '%s' "$1" | sed 's/[\\"]/\\&/g')"; }

# window_reload: niri reads its files again. It watches them too; this makes the change land now.
window_reload() { niri msg action load-config-file >/dev/null 2>&1 || true; }

# window_write <file> <header> < body: the file, whole, only when it changes.
window_write() {
  local f=$1 tmp
  mkdir -p "${f%/*}"
  tmp=$(mktemp "$f.XXXXXX")
  { printf '// %s\n' "$2"; cat; } > "$tmp"
  if cmp -s "$tmp" "$f"; then rm -f "$tmp"; else mv -f "$tmp" "$f"; fi
}

# --- Workspace names ---------------------------------------------------------------------------------------

# window_name_why <name>: why a name cannot be a workspace's, or nothing when it can. niri reads a word that is
# a number as a workspace's place (focus-workspace 2), so a name is never only a number.
window_name_why() {
  local n=$1
  if [[ -z "$n" ]]; then echo "A name needs a word"
  elif (( ${#n} > 24 )); then echo "Up to 24 letters"
  elif [[ "$n" =~ ^[+-]?[0-9]+$ ]]; then echo "A name is more than a number. Use a word to distinguish it from a workspace position."
  elif [[ "$n" == *[[:cntrl:]]* ]]; then echo "Only letters, numbers, spaces and marks"
  fi
}

# window_trim <text>: without spaces at either end.
window_trim() { printf '%s' "$1" | sed 's/^[[:space:]]*//; s/[[:space:]]*$//'; }

# window_names: the names you gave, in the order you gave them.
window_names() { [[ -f "$window_names_list" ]] && grep -v '^[[:space:]]*$' "$window_names_list" || true; }

# window_has_name <name>: true when a name is one of yours, letters in any case (niri matches names so).
window_has_name() {
  local want n
  want=$(printf '%s' "$1" | tr '[:upper:]' '[:lower:]')
  while IFS= read -r n; do [[ "$(printf '%s' "$n" | tr '[:upper:]' '[:lower:]')" == "$want" ]] && return 0; done <<< "$(window_names)"
  return 1
}

# window_render_names < names: workspaces.kdl. A named workspace is there after a restart, empty or not.
window_render_names() {
  local n
  mkdir -p "${window_names_list%/*}"
  grep -v '^[[:space:]]*$' > "$window_names_list.tmp" || true
  mv -f "$window_names_list.tmp" "$window_names_list"
  while IFS= read -r n; do [[ -n "$n" ]] && printf 'workspace %s\n' "$(window_kdl_string "$n")"; done < "$window_names_list" |
    window_write "$window_names_kdl" "Your named workspaces (takumi window name, docs/the-strip.md). Written whole by that command."
}

# --- Where an app opens ------------------------------------------------------------------------------------

# window_app_ok <app-id>: true for an app id a rule can name safely.
window_app_ok() { [[ "$1" =~ ^[A-Za-z0-9._-]+$ ]]; }

# window_places: app-id <TAB> workspace name, one a line.
window_places() { [[ -f "$window_places_list" ]] && grep -v '^[[:space:]]*$' "$window_places_list" || true; }

# window_place_of <app-id>: the workspace an app always opens on, or nothing.
window_place_of() { window_places | awk -F '\t' -v a="$1" '$1 == a { print $2; exit }'; }

# window_render_places < app-id TAB name lines: places.kdl, one rule an app. niri opens the app on that
# workspace when it is there, and on the one in use when it is not.
window_render_places() {
  local app name re
  mkdir -p "${window_places_list%/*}"
  grep -v '^[[:space:]]*$' > "$window_places_list.tmp" || true
  mv -f "$window_places_list.tmp" "$window_places_list"
  while IFS=$'\t' read -r app name; do
    [[ -n "$app" && -n "$name" ]] || continue
    window_app_ok "$app" || continue
    re=$(printf '%s' "$app" | sed 's/[.]/\\./g')
    printf 'window-rule {\n    match app-id=r#"^%s$"#\n    open-on-workspace %s\n}\n' "$re" "$(window_kdl_string "$name")"
  done < "$window_places_list" |
    window_write "$window_places_kdl" "Apps that open on a workspace of yours (takumi window place, docs/the-strip.md). Written whole by that command."
}

# --- See-through apps ---------------------------------------------------------------------------------------

# window_clear_apps: the apps you made see-through, one app id a line.
window_clear_apps() { [[ -f "$window_clear_list" ]] && grep -v '^[[:space:]]*$' "$window_clear_list" || true; }

# window_is_clear <app-id>: true when the app is see-through.
window_is_clear() { grep -qxF "$1" <<< "$(window_clear_apps)"; }

# window_render_clear < app ids: see-through.kdl, one rule for them all. niri's opacity rule covers the whole
# window, its words too (its wiki, Window Rules: opacity); with glass on, what shows through is blurred.
window_render_clear() {
  local app re="" r
  mkdir -p "${window_clear_list%/*}"
  grep -v '^[[:space:]]*$' > "$window_clear_list.tmp" || true
  mv -f "$window_clear_list.tmp" "$window_clear_list"
  {
    while IFS= read -r app; do
      window_app_ok "$app" || continue
      r=$(printf '%s' "$app" | sed 's/[.]/\\./g')
      printf '    match app-id=r#"^%s$"#\n' "$r"; re=yes
    done < "$window_clear_list"
  } > "$window_clear_list.rules"
  if [[ -n "$re" ]]; then
    { printf 'window-rule {\n'; cat "$window_clear_list.rules"; printf '    opacity %s\n}\n' "$window_clear_opacity"; }
  else
    :
  fi | window_write "$window_clear_kdl" "Apps you made see-through (takumi window see-through, docs/the-strip.md). Written whole by that command."
  rm -f "$window_clear_list.rules"
}

# --- Hot corners -------------------------------------------------------------------------------------------

# window_corners_now: the corners that open the overview, "off", or "top-left" (niri's own choice) when you
# never chose.
window_corners_now() {
  [[ -f "$window_corners" ]] || { echo top-left; return; }
  if grep -qE '^[[:space:]]*off[[:space:]]*$' "$window_corners"; then echo off; return; fi
  local c out=""
  for c in $window_corner_names; do grep -qE "^[[:space:]]*${c}[[:space:]]*\$" "$window_corners" && out+="${out:+ }$c"; done
  echo "${out:-top-left}"
}

# window_corner_words <corner>: "the top-left corner".
window_corner_words() {
  case "$1" in
    top-left) words "the top-left corner" ;; top-right) words "the top-right corner" ;;
    bottom-left) words "the bottom-left corner" ;; bottom-right) words "the bottom-right corner" ;;
  esac
}

# --- A drawing tablet --------------------------------------------------------------------------------------

# window_tablets: the names of the drawing tablets plugged in, from udev (ID_INPUT_TABLET), one a line.
window_tablets() {
  command -v udevadm >/dev/null || return 0
  udevadm info --export-db 2>/dev/null | awk 'BEGIN { RS = "" } /E: ID_INPUT_TABLET=1/ && /E: NAME="/ {
    i = index($0, "E: NAME=\""); s = substr($0, i + 9); print substr(s, 1, index(s, "\"") - 1) }' | sort -u
}

# window_tablet_now: "all" (every screen together, niri's own choice), "focused" (the screen in use) or a
# screen's name.
window_tablet_now() {
  [[ -f "$window_tablet" ]] || { echo all; return; }
  if grep -q 'map-to-focused-output' "$window_tablet"; then echo focused; return; fi
  sed -n 's/^[[:space:]]*map-to-output "\(.*\)"[[:space:]]*$/\1/p' "$window_tablet" | head -n 1 | grep . || echo all
}
