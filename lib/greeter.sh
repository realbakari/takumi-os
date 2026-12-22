#!/usr/bin/env bash
# What the login screen knows of how you read: your clock and its face, your text size, and whether things move.
# Sourced by lib/theme.sh, lib/clock.sh, lib/display.sh and commands/switch/motion, which call greeter_reading after
# writing one of them; runs on bash 3.2. The look itself is theme_sync_greeter's (lib/theme.sh). See docs/shell.md.

# greeter_reading: those lines of clock.toml and shell.toml, and no other of yours (your cities stay yours), in the
# login screen's folder (TAKUMI_GREETER_DIR in tests), which anyone can read before you log in.
greeter_reading() {
  local g=${TAKUMI_GREETER_DIR:-/var/lib/takumi/greeter} of keys tmp
  [[ -d "$g" && -w "$g" ]] || return 0
  for of in clock shell; do
    if [[ $of == clock ]]; then keys='format|face'; else keys='font_size|reduce_motion'; fi
    tmp=$(mktemp "$g/$of.XXXXXX" 2>/dev/null) || return 0
    grep -E "^($keys)[[:space:]]*=" "$HOME/.config/takumi/$of.toml" > "$tmp" 2>/dev/null || true
    chmod 0644 "$tmp" 2>/dev/null && mv -f "$tmp" "$g/$of.toml" 2>/dev/null || rm -f "$tmp"
  done
}
