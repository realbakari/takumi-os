#!/usr/bin/env bash
# Whether what is running now was started by Hands' own input (docs/hands.md, "never ends your session"). Hands
# writes a line "<epoch ms> <kind>" to $XDG_RUNTIME_DIR/takumi/hands/own for every key and press it injects
# (lib/hands/act.py). A command that ends the session (takumi power off, restart, logout, sleep, hibernate,
# takumi lock) asks hands_drove_this first and refuses when Hands is on and its last act was under 1.5 s ago: a
# press Hands made on the Core's own Shut down, or Enter on a Palette row it typed. Yours always go through.
# Sourced; runs on bash 3.2; words.sh is loaded only to say the refusal.

hands_drove_this() {
  local d="${XDG_RUNTIME_DIR:-/tmp}/takumi/hands" pid last now
  [[ -f "$d/own" && -f "$d/pid" ]] || return 1
  pid=$(cat "$d/pid" 2>/dev/null || true)
  [[ "$pid" =~ ^[0-9]+$ ]] && kill -0 "$pid" 2>/dev/null || return 1
  last=$(tail -n 1 "$d/own" 2>/dev/null | cut -d' ' -f1)
  [[ "$last" =~ ^[0-9]+$ ]] || return 1
  now=$(date +%s%3N 2>/dev/null)
  [[ "$now" =~ ^[0-9]+$ ]] || now=$(( $(date +%s) * 1000 ))
  (( now - last > -1000 && now - last < 1500 ))   # -1000: where date has no %3N, now is whole seconds
}

# hands_refuse_session: say why on stderr (in the person's language when Words has it) and exit 1.
hands_refuse_session() {
  local line="Hands does not end your session; do that yourself." here=${BASH_SOURCE[0]%/*}
  declare -F words >/dev/null || { [[ -f "$here/words.sh" ]] && . "$here/words.sh"; } 2>/dev/null || true
  if declare -F words >/dev/null; then line=$(words "$line"); fi
  echo "takumi: $line" >&2
  exit 1
}
