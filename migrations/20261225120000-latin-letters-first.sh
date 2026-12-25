#!/usr/bin/env bash
# Migration: Setup used to write a keyboard without Latin letters (Russian, Greek, Arabic...) for the computer by
# itself, and then no password in Latin letters could be typed on the start screen, the Lock or in the desktop, not
# even the one that would mend it. niri now reads takumi/keyboard.kdl when it is there (docs/harmony-keys.md), and on
# such a computer it is written: US English first, Left Alt + Right Alt to your own. The start screen follows with
# takumi doctor fix, which says so and needs your password; that takes the file away again.
set -euo pipefail
f="$HOME/.config/niri/takumi/defaults.kdl"
[[ -f "$f" && ! -L "$f" ]] || exit 0
if ! grep -q '"keyboard.kdl"' "$f"; then
  grep -q '^include optional=true "input.kdl"' "$f" || exit 0
  cp -p "$f" "$f.bak-keyboard-$(date +%Y%m%d%H%M%S)"
  tmp=$(mktemp "$f.XXXXXX"); trap 'rm -f "$tmp"' EXIT
  awk '{ print }
    /^include optional=true "input[.]kdl"/ && !done {
      print "// US English in front of a keyboard without Latin letters, so a password can be typed, until the system'"'"'s own list"
      print "// has it (takumi doctor fix, docs/harmony-keys.md). Missing on nearly every computer."
      print "include optional=true \"keyboard.kdl\""
      done = 1
    }' "$f" > "$tmp"
  chmod --reference="$f" "$tmp" 2>/dev/null || chmod 644 "$tmp"
  mv "$tmp" "$f"
fi
here=$(dirname "$(readlink -f "$0")")
for l in "$here/../lib/setup.sh" /usr/share/takumi/lib/setup.sh; do [[ -f "$l" ]] && { . "$l"; break; }; done
declare -F setup_xkb >/dev/null || exit 0
conf=${TAKUMI_ETC:-/etc}/vconsole.conf
layouts=$(sed -n 's/^XKBLAYOUT=//p' "$conf" 2>/dev/null | tr -d '"' | tail -n 1 || true)
variants=$(sed -n 's/^XKBVARIANT=//p' "$conf" 2>/dev/null | tr -d '"' | tail -n 1 || true)
[[ "$layouts" =~ ^[a-z]{2,8}(,[a-z]{2,8})*$ && "$variants" =~ ^[A-Za-z0-9_,-]*$ ]] || exit 0
setup_latin "${layouts%%,*}" && exit 0
setup_xkb "${layouts%%,*}" "${variants%%,*}"
printf '// Written by a migration: your password is typed in Latin letters. "takumi doctor fix" makes it so everywhere.\ninput { keyboard { xkb { layout "%s"; variant "%s"; options "%s"; }; }; }\n' \
  "$SETUP_LAYOUTS" "$SETUP_VARIANTS" "$SETUP_OPTIONS" > "$HOME/.config/niri/takumi/keyboard.kdl"
