#!/usr/bin/env bash
# Your own hooks: programs in ~/.config/takumi/on/ that Takumi runs when something happens (theme-change,
# update-ready). Sourced by the commands that raise an event; runs on bash 3.2. See docs/phase-themes.md.

# hooks_run <event> [args...]: runs ~/.config/takumi/on/<event> when it is executable, then each executable
# file in ~/.config/takumi/on/<event>.d/ in name order, each with the args, stdin closed and at most
# TAKUMI_HOOK_SECONDS (30) seconds. What they print goes to ~/.local/state/takumi/hooks.log. A hook that fails
# or hangs is written down there and never fails the caller. An event is lowercase words and hyphens, never a
# path: anything else returns 2 and runs nothing.
hooks_run() {
  local event=${1:-} on="$HOME/.config/takumi/on" log="$HOME/.local/state/takumi/hooks.log" h rc
  local seconds=${TAKUMI_HOOK_SECONDS:-30}
  [[ "$event" =~ ^[a-z][a-z0-9-]*$ ]] || { echo "takumi: no hook event called '$event'" >&2; return 2; }
  shift
  local hooks=()
  [[ -f "$on/$event" && -x "$on/$event" ]] && hooks+=("$on/$event")
  for h in "$on/$event.d"/*; do [[ -f "$h" && -x "$h" ]] && hooks+=("$h"); done
  (( ${#hooks[@]} )) || return 0
  mkdir -p "${log%/*}" 2>/dev/null || return 0
  for h in "${hooks[@]}"; do
    printf '%s %s: %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$event" "$h" >> "$log" 2>/dev/null || true
    rc=0
    if command -v timeout >/dev/null; then
      timeout -k 5 "$seconds" "$h" "$@" < /dev/null >> "$log" 2>&1 || rc=$?
    else
      "$h" "$@" < /dev/null >> "$log" 2>&1 || rc=$?
    fi
    if (( rc == 124 )); then printf '  stopped after %s seconds\n' "$seconds" >> "$log" 2>/dev/null || true
    elif (( rc )); then printf '  exit %s\n' "$rc" >> "$log" 2>/dev/null || true; fi
  done
  return 0
}
