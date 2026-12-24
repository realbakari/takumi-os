#!/usr/bin/env bash
# Asking the running shell, or an app's window that is open already, to do something. Sourced by commands; runs on
# bash 3.2.
#
#   shell_call -c takumi <target> <function> [value...]      the desktop's shell
#   shell_call -p <app.qml> <target> <function> [value...]   an app's own process
#
# What it answers is printed; status 1 when nothing took it. Every value is passed on whole. `qs ipc` by itself does
# neither (Quickshell 0.3.2): it reads a value written [a,b] as a list, so "[]" arrives as nothing and '["ls","-l"]'
# as two values; it takes one that starts with "-" for an option; and it ends with 0 even when it says that the
# function is not there or was given too few values.
shell_call() {
  local how=$1 which=$2 value out values=() dash=()
  shift 2
  for value; do
    [[ "$value" == \[*\] ]] && value+=" "       # no longer a list; JSON and a line of words both read the same
    # Without the separator, qs can parse a handler named show as ipc show.
    [[ "$value" == -* || "$value" == show ]] && dash=(--)
    values+=("$value")
  done
  out=$(qs "$how" "$which" ipc --any-display call ${dash[@]+"${dash[@]}"} ${values[@]+"${values[@]}"} 2>/dev/null) || return 1
  case "$out" in "Too few arguments provided"* | "Too many arguments provided"* | "Function not found"* | "Target not found"*) return 1 ;; esac
  [[ -z "$out" ]] || printf '%s\n' "$out"
}

# app_start <app.qml> <name>: starts an app's window and waits only until it is known to have loaded. One that cannot
# load ends within a fifth of a second with a status, while one that loads stays; so its opening is said when it is
# true. Status 1, with the reason on stderr and a notice (an app opened from the Core has no terminal to say it in).
app_start() {
  local qml=$1 name=$2 pid i rc=0 why
  if command -v setsid >/dev/null; then setsid qs -p "$qml" </dev/null >/dev/null 2>&1 &
  else qs -p "$qml" </dev/null >/dev/null 2>&1 & fi
  pid=$!
  for i in 1 2 3 4 5 6 7 8 9 10 11 12; do
    kill -0 "$pid" 2>/dev/null || { wait "$pid" || rc=$?; break; }
    sleep 0.05
  done
  (( rc != 0 )) || return 0
  why=$(qs -p "$qml" log 2>/dev/null | sed -e $'s/\x1b\\[[0-9;]*m//g' -ne 's/^ *ERROR: *caused by *//p' | tail -n 1) || why=""
  declare -F words >/dev/null || . "$(dirname "${BASH_SOURCE[0]}")/words.sh"
  words -v name "{name} could not open" name="$name"
  echo "$name${why:+: $why}" >&2
  takumi notice warn "$name" "Its window did not load" >/dev/null 2>&1 || true
  return 1
}
