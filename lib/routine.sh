#!/usr/bin/env bash
# Routines (docs/routines.md): steps Ask did for you, kept under a name to run again, on demand or on a schedule.
# Sourced by commands/routine/* after lib/intent.sh and lib/core.sh, not run. Runs on bash 3.2 (the tests use a
# fake systemctl on macOS); jq does every piece of JSON.
#
# A routine is ~/.config/takumi/routines/<file>.toml, written here and readable by people:
#   name = "Morning"                       what you called it
#   request = "dim the screen and ..."     what you asked Ask, when it was kept from a conversation
#   schedule = "daily 07:30"               on demand · daily HH:MM · weekly mon HH:MM · login · plugged in · drive
#   paused = false
#   [[step]]                               one per step, in order
#   run = "takumi display brightness 30"   the exact takumi line, as Intent ran it
#   ask = false                            true: asks before it runs, every time
# Only a risk 0 step may run without asking: a risk 1 or 2 step changes the system, needs your password or
# touches rooms and disks, so it asks every time, whatever its file says. Its last run is kept in
# ~/.local/state/takumi/routines/<file>.json; its schedule is a systemd user unit, takumi-routine-<file>.

# A schedule is said on the person's clock (clock_say).
declare -F clock_say >/dev/null || . "${BASH_SOURCE[0]%/*}/clock.sh"

routine_dir="$HOME/.config/takumi/routines"
routine_state="$HOME/.local/state/takumi/routines"
routine_units="$HOME/.config/systemd/user"
routine_run_dir="${XDG_RUNTIME_DIR:-$HOME/.local/state/takumi}"
routine_why=""     # why the last step failed, in words

routine_slug() {  # <name>: the file's name for it: lowercase letters, digits and hyphens, 40 at most
  local s
  s=$(printf '%s' "$1" | LC_ALL=C tr '[:upper:]' '[:lower:]' | LC_ALL=C sed 's/[^a-z0-9][^a-z0-9]*/-/g; s/^-*//; s/-*$//' | cut -c1-40)
  s=${s%-}
  [[ -n "$s" ]] || return 1
  printf '%s' "$s"
}

routine_file() {  # <name or file name>: the routine's file; fails, with routine_why, when there is none
  local s
  s=$(routine_slug "$1") || { words -v routine_why "A routine needs a name."; return 1; }
  [[ -f "$routine_dir/$s.toml" ]] || { words -v routine_why "There is no routine called {name}." name="$1"; return 1; }
  printf '%s' "$routine_dir/$s.toml"
}

# The file as JSON: {name, request, schedule, paused, steps: [{run, ask}]}. Strings are TOML basic strings, which
# for what routine_write writes are JSON strings; a line that is not `key = value` is skipped.
routine_jq_read='
def value: if startswith("\"") then (capture("^(?<s>\"([^\"\\\\]|\\\\.)*\")").s | fromjson)
           elif test("^true\\b") then true elif test("^false\\b") then false
           else sub("\\s*#.*$"; "") end;
(split("\n") | reduce .[] as $raw ({steps: []};
  ($raw | sub("^\\s+"; "") | sub("\\s+$"; "")) as $l
  | if $l == "" or ($l | startswith("#")) then .
    elif $l == "[[step]]" then .steps += [{}]
    elif ($l | test("^[a-z_]+\\s*=")) then
      ($l | capture("^(?<k>[a-z_]+)\\s*=\\s*(?<v>.*)$")) as $kv
      | (try ($kv.v | value) catch null) as $v
      | if (.steps | length) > 0 then .steps[-1][$kv.k] = $v else .[$kv.k] = $v end
    else . end))
| {name: (.name // ""), request: (.request // ""), schedule: (.schedule // "on demand"), paused: (.paused == true),
   steps: [.steps[] | select((.run | type) == "string") | {run, ask: (.ask != false)}]}'
routine_read() { jq -Rsc "$routine_jq_read" < "$1"; }

routine_write() {  # <file> <json>: writes the routine, whole, through a file beside it
  mkdir -p "${1%/*}"
  jq -r '
    "# A routine: steps Ask did for you, kept to run again (docs/routines.md). takumi routine changes it, and so",
    "# may you: each step is one takumi line; ask = true asks before it runs, every time. Only risk 0 runs unasked.",
    "name = \(.name | tojson)",
    (if (.request // "") != "" then "request = \(.request | tojson)" else empty end),
    "schedule = \(.schedule | tojson)",
    "paused = \(.paused == true)",
    (.steps[] | "", "[[step]]", "run = \(.run | tojson)", "ask = \(.ask == true)")' <<< "$2" > "$1.new" && mv "$1.new" "$1"
}

# --- Steps: a takumi line, checked against what Intent may run ---

# routine_call <manifest> <line>: the line as a checked call (intent_call's {group, name, args, line, risk, ...}),
# or {why}. The line's words are split as Intent quotes them: bare words, or "..." with \ before " \ $ and `.
routine_call() {
  local ta
  ta=$(jq -c --arg l "$2" '
    [$l | scan("\"(?:[^\"\\\\]|\\\\.)*\"|[^\\s\"]+") | if startswith("\"") then .[1:-1] | gsub("\\\\(?<c>.)"; .c) else . end] as $w
    | if ($w | length) < 2 or $w[0] != "takumi" then {why: "not a takumi line"}
      elif any(.[]; .group == $w[1] and .name == ($w[2] // "")) then {tool: ($w[1] + "_" + $w[2]), input: {args: $w[3:]}}
      else {tool: ($w[1] + "_main"), input: {args: $w[2:]}} end' <<< "$1")
  if [[ -n "$(jq -r '.why // ""' <<< "$ta")" ]]; then jq -cn --arg l "$2" '{why: ($l + " is not a takumi line.")}'; return 0; fi
  intent_call "$1" "$(jq -r .tool <<< "$ta")" "$(jq -c .input <<< "$ta")"
}

routine_words() {  # <call>: the step in plain words, its summary, as a person reads it
  jq -r '(if (.summary // "") != "" then .summary elif (.title // "") != "" then .title else .line end) | rtrimstr(".")' <<< "$1"
}

# --- Schedules ---

routine_days="mon tue wed thu fri sat sun"

# routine_schedule <words...>: the schedule as the file keeps it, from what a person or the window says:
# "on demand", "daily 7:30", "every day at 07:30", "weekly monday 7:30", "login", "plugged in", "drive".
routine_schedule() {
  local w d t h m
  w=$(printf '%s' "$*" | LC_ALL=C tr '[:upper:]' '[:lower:]' | sed 's/^ *//; s/ *$//; s/  */ /g; s/ at / /g; s/^every day /daily /; s/^every /weekly /')
  case "$w" in
    ""|"on demand"|demand|manual|never) echo "on demand"; return 0 ;;
    login|"at login"|"on login") echo login; return 0 ;;
    plugged|"plugged in"|"when plugged in"|charger|power) echo "plugged in"; return 0 ;;
    drive|"drive connected"|"when a drive is connected"|"a drive"|usb) echo drive; return 0 ;;
  esac
  case "$w" in
    "daily "*) d=""; t=${w#daily } ;;
    "weekly "*) w=${w#weekly }; d=${w%% *}; d=$(printf '%s' "$d" | cut -c1-3); t=${w#* } ;;
    *) return 1 ;;
  esac
  [[ -z "$d" || " $routine_days " == *" $d "* ]] || return 1
  [[ "$t" =~ ^([0-9]{1,2}):([0-9]{2})$ ]] || return 1
  h=$((10#${BASH_REMATCH[1]})); m=$((10#${BASH_REMATCH[2]}))
  (( h < 24 && m < 60 )) || return 1
  if [[ -n "$d" ]]; then printf 'weekly %s %02d:%02d\n' "$d" "$h" "$m"; else printf 'daily %02d:%02d\n' "$h" "$m"; fi
}

routine_schedule_words() {  # <schedule>: for people
  local s=$1 t
  t=$(clock_say "${s##* }")
  case "$s" in
    daily\ *) words "Every day at {time}" time="$t" ;;
    "weekly mon "*) words "Every Monday at {time}" time="$t" ;;
    "weekly tue "*) words "Every Tuesday at {time}" time="$t" ;;
    "weekly wed "*) words "Every Wednesday at {time}" time="$t" ;;
    "weekly thu "*) words "Every Thursday at {time}" time="$t" ;;
    "weekly fri "*) words "Every Friday at {time}" time="$t" ;;
    "weekly sat "*) words "Every Saturday at {time}" time="$t" ;;
    "weekly sun "*) words "Every Sunday at {time}" time="$t" ;;
    login) words "At login" ;;
    "plugged in") words "When plugged in" ;;
    drive) words "When a drive is connected" ;;
    *) words "On demand" ;;
  esac
}

routine_unit() { printf 'takumi-routine-%s' "$1"; }

routine_systemctl() { command -v systemctl >/dev/null || return 1; systemctl --user "$@" >/dev/null 2>&1; }

# routine_units_write <file name> <schedule> <paused true|false>: the routine's systemd user units, as its schedule
# says: a timer for a time, a service started with the session for login, a path unit for the charger (the
# battery's state, which takumi power battery rewrites every two minutes) and for drives (the list takumi drive
# watch keeps of what it opened). On demand has none. Returns 1, with routine_why, when systemd says no.
routine_units_write() {
  local slug=$1 schedule=$2 paused=$3 unit router cal="" kind="" watch="" when="" u
  unit=$(routine_unit "$slug")
  router=$(command -v takumi || echo /usr/bin/takumi)
  for u in timer path service; do [[ ! -f "$routine_units/$unit.$u" ]] || routine_systemctl disable --now "$unit.$u" || true; done
  rm -f "$routine_units/$unit.timer" "$routine_units/$unit.path" "$routine_units/$unit.service"
  case "$schedule" in
    daily\ *) kind=timer; cal="*-*-* ${schedule#daily }:00" ;;
    weekly\ *) kind=timer; u=${schedule#weekly }; cal="$(printf '%s' "${u%% *}" | cut -c1 | tr '[:lower:]' '[:upper:]')$(printf '%s' "${u%% *}" | cut -c2-3) *-*-* ${u#* }:00" ;;
    login) kind=login ;;
    "plugged in") kind=path; watch="%t/takumi-battery"; when=" --when plugged" ;;
    drive) kind=path; watch="%t/takumi-drives-open"; when=" --when drive" ;;
    *) routine_systemctl daemon-reload || true; return 0 ;;
  esac
  mkdir -p "$routine_units"
  {
    echo "# Takumi: the routine $slug (~/.config/takumi/routines/$slug.toml), written by the routine commands. docs/routines.md"
    echo "[Unit]"
    echo "Description=Takumi routine: $slug"
    echo "After=graphical-session.target"
    echo
    echo "[Service]"
    echo "Type=oneshot"
    echo "ExecStart=$router routine run $slug --scheduled$when"
    if [[ $kind == login ]]; then echo; echo "[Install]"; echo "WantedBy=graphical-session.target"; fi
  } > "$routine_units/$unit.service"
  if [[ $kind == timer ]]; then
    printf '%s\n' "# Takumi: when the routine $slug runs (docs/routines.md)" "[Timer]" "OnCalendar=$cal" "Persistent=true" "" \
      "[Install]" "WantedBy=timers.target" > "$routine_units/$unit.timer"
  elif [[ $kind == path ]]; then
    printf '%s\n' "# Takumi: when the routine $slug runs (docs/routines.md)" "[Path]" "PathChanged=$watch" "Unit=$unit.service" "" \
      "[Install]" "WantedBy=paths.target" > "$routine_units/$unit.path"
  fi
  routine_systemctl daemon-reload || { words -v routine_why "systemd did not take the routine's schedule."; return 1; }
  [[ "$paused" == true ]] && return 0
  case $kind in
    timer) u="$unit.timer" ;; path) u="$unit.path" ;; login) u="$unit.service" ;;
  esac
  # A login routine is only enabled: starting it now would run it now.
  if [[ $kind == login ]]; then routine_systemctl enable "$u" || { words -v routine_why "systemd did not start the routine's schedule."; return 1; }
  else routine_systemctl enable --now "$u" || { words -v routine_why "systemd did not start the routine's schedule."; return 1; }; fi
}

routine_units_pause() {  # <file name> <true|false>: stops or starts its schedule, leaving the units in place
  local unit u
  unit=$(routine_unit "$1")
  for u in timer path; do
    [[ -f "$routine_units/$unit.$u" ]] || continue
    if [[ "$2" == true ]]; then routine_systemctl disable --now "$unit.$u" || true; else routine_systemctl enable --now "$unit.$u" || return 1; fi
  done
  if [[ ! -f "$routine_units/$unit.timer" && ! -f "$routine_units/$unit.path" && -f "$routine_units/$unit.service" ]]; then
    if [[ "$2" == true ]]; then routine_systemctl disable "$unit.service" || true; else routine_systemctl enable "$unit.service" || return 1; fi
  fi
  return 0
}

routine_units_remove() {  # <file name>
  local unit u
  unit=$(routine_unit "$1")
  for u in timer path service; do
    [[ -f "$routine_units/$unit.$u" ]] || continue
    routine_systemctl disable --now "$unit.$u" || true
    rm -f "$routine_units/$unit.$u"
  done
  routine_systemctl daemon-reload || true
}

routine_next() {  # <file name> <schedule> <paused>: when a timed routine runs next, "YYYY-MM-DD HH:MM", from systemd
  [[ "$3" != true ]] || return 0
  case "$2" in daily\ *|weekly\ *) ;; *) return 0 ;; esac
  command -v systemctl >/dev/null || return 0
  systemctl --user show -p NextElapseUSecRealtime --value "$(routine_unit "$1").timer" 2>/dev/null \
    | sed -n 's/.*\([0-9]\{4\}-[0-9][0-9]-[0-9][0-9] [0-9][0-9]:[0-9][0-9]\).*/\1/p' | head -n 1
}

routine_last() {  # <file name>: its last run as JSON, {at, result, said, step}, or null
  if [[ -f "$routine_state/$1.json" ]]; then jq -c . "$routine_state/$1.json" 2>/dev/null || echo null; else echo null; fi
}

routine_remember() {  # <file name> <result: done|failed|waiting|stopped> <said> [step]
  mkdir -p "$routine_state"
  jq -cn --arg at "$(date '+%Y-%m-%d %H:%M')" --arg r "$2" --arg s "$3" --arg n "${4:-}" \
    '{at: $at, result: $r, said: $s} + (if $n == "" then {} else {step: ($n | tonumber)} end)' > "$routine_state/$1.json.new" &&
    mv "$routine_state/$1.json.new" "$routine_state/$1.json"
}

# routine_tell <done|failed|waiting> <name> <detail>: the notice every run leaves: a message in the Core, kept in
# Everything today, through the notification server; a notice in the Core without notify-send.
routine_tell() {
  local icon=check
  case "$1" in failed) icon=warn ;; waiting) icon=bell ;; esac
  if command -v notify-send >/dev/null; then
    notify-send --app-name=Routines --icon=takumi-ask "$2" "$3" >/dev/null 2>&1 && return 0
  fi
  takumi notice "$icon" "$2" "$3" -1 8 >/dev/null 2>&1 || true
}

# routine_list_json <manifest>: every routine, as the window shows it: its file name, name, request, schedule in
# the file's words and in people's, paused, the next and last run, and each step with its words, risk, and
# whether it asks (always, from risk 1) or may stop asking.
routine_list_json() {
  local f slug r steps s call sched paused
  for f in "$routine_dir"/*.toml; do
    [[ -f "$f" ]] || continue
    slug=$(basename "$f" .toml)
    r=$(routine_read "$f" 2>/dev/null) || continue
    steps=()
    while IFS= read -r s; do
      [[ -n "$s" ]] || continue
      call=$(routine_call "$1" "$(jq -r .run <<< "$s")")
      steps+=("$(jq -c --argjson c "$call" --arg w "$(routine_words "$call")" '{run, ask: (.ask or (($c.risk // 0) > 0)),
        words: (if $c.why then "" else $w end), risk: ($c.risk // 0), locked: (($c.risk // 0) > 0), broken: ($c.why != null)}' <<< "$s")")
    done < <(jq -c '.steps[]' <<< "$r")
    sched=$(jq -r .schedule <<< "$r"); paused=$(jq -r .paused <<< "$r")
    jq -c --arg slug "$slug" --arg words "$(routine_schedule_words "$sched")" --arg next "$(routine_next "$slug" "$sched" "$paused")" \
      --argjson last "$(routine_last "$slug")" --argjson steps "$(printf '%s\n' ${steps[@]+"${steps[@]}"} | jq -sc .)" \
      '{id: $slug, name: (if .name == "" then $slug else .name end), request, schedule, when: $words, paused, next: $next, last: $last, steps: $steps}' <<< "$r"
  done | jq -sc 'sort_by(.name | ascii_downcase)'
}
