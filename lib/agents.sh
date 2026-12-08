#!/usr/bin/env bash
# Coding agents Takumi opened, and what each is doing (docs/development.md, "Agents report back").
#
# Each session is a file, $XDG_RUNTIME_DIR/takumi/agents/<session>.json: {session, agent, name, pid, dir,
# since, state, changed, window}. state is working, waiting (it asked you something) or idle (it finished
# its turn and waits for the next). takumi agent run writes it as the agent starts; the agent's own hooks
# call takumi agent report as it goes. agents.json beside them is every live session, newest first, written
# whole after each change: the Core at rest watches it (shell/Core/Rest.qml). A session whose process has
# ended is dropped the next time anything is written. Nothing here leaves the computer.

agents_dir="${XDG_RUNTIME_DIR:-$HOME/.cache}/takumi/agents"
agents_summary="${XDG_RUNTIME_DIR:-$HOME/.cache}/takumi/agents.json"

agents_now() { printf '%s' "${TAKUMI_NOW:-$(date +%s)}"; }
agents_alive() { [[ -n "$1" && "$1" != 0 ]] && kill -0 "$1" 2>/dev/null; }

# agents_label <agent>: its name as a person says it.
agents_label() { case "$1" in claude) echo "Claude Code" ;; codex) echo "Codex" ;; opencode) echo "OpenCode" ;; *) echo "$1" ;; esac; }

# agents_write <session> <json>: one session's file, whole, then the summary.
agents_write() {
  mkdir -p "$agents_dir"
  printf '%s\n' "$2" > "$agents_dir/$1.json.tmp" && mv -f "$agents_dir/$1.json.tmp" "$agents_dir/$1.json"
  agents_sum
}

# agents_sum: agents.json from the live sessions; the files of ended ones go.
agents_sum() {
  local f pid out="" one
  mkdir -p "$agents_dir"
  for f in "$agents_dir"/*.json; do
    [[ -f "$f" ]] || continue
    pid=$(jq -r '.pid // 0' "$f" 2>/dev/null || echo 0)
    if agents_alive "$pid"; then one=$(jq -c . "$f" 2>/dev/null) && out+="$one"$'\n'; else rm -f "$f"; fi
  done
  printf '%s' "$out" | jq -sc 'sort_by(-.since)' > "$agents_summary.tmp" && mv -f "$agents_summary.tmp" "$agents_summary"
}

# agents_window <pid>: the niri window whose process is this one or one it came from (the terminal the agent
# runs in), by walking up the parents. Prints nothing when none is found.
agents_window() {
  local p=$1 wins id n=0
  command -v niri >/dev/null || return 0
  wins=$(niri msg --json windows 2>/dev/null) || return 0
  while [[ -n "$p" && "$p" != 0 && "$p" != 1 && $n -lt 12 ]]; do
    id=$(jq -r --argjson p "$p" '[.[] | select(.pid == $p) | .id] | first // empty' <<< "$wins" 2>/dev/null || true)
    [[ -z "$id" ]] || { printf '%s' "$id"; return 0; }
    p=$(awk '{ print $4 }' "/proc/$p/stat" 2>/dev/null || true); n=$((n + 1))
  done
}

# agents_focused <window>: true when that window is the one in use.
agents_focused() {
  [[ -n "$1" ]] && command -v niri >/dev/null || return 1
  [[ "$(niri msg --json focused-window 2>/dev/null | jq -r '.id // empty' 2>/dev/null)" == "$1" ]]
}

# agents_since <seconds>: how long, in a person's words.
agents_since() {
  local s=$1
  if (( s < 60 )); then echo "under a minute"; elif (( s < 3600 )); then echo "$(( s / 60 )) min"
  else echo "$(( s / 3600 )) h $(( s % 3600 / 60 )) min"; fi
}

# agents_where <dir>: the folder as a person reads it, ~ for home.
agents_where() { local d=$1; [[ "$d" == "$HOME"* ]] && d="~${d#"$HOME"}"; printf '%s' "$d"; }
