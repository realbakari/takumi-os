#!/usr/bin/env bash
# Focus (docs/focus.md): a work session set up in one press and ended with a line on what you did. Sourced by
# commands/focus/* and commands/palette/focus, never run; needs lib/clock.sh (a session's time is a Takumi timer,
# so the Core at rest and Today show what is left) and lib/apps.sh (a kind's apps). Runs on bash 3.2 with GNU or
# BSD tools: the tests use fake systemd, niri, notify-send and takumi commands on macOS.
#
#   ~/.local/state/takumi/focus/session   the session: key=value lines (focus_fields); kept through a restart
#   ~/.local/state/takumi/focus/before    what the session changed and what it was before, to put it back
#   $XDG_RUNTIME_DIR/takumi-focus         a copy of the session for anything that shows it (the mode, docs/focus.md)
#   ~/.local/state/takumi/focus.tsv       one line per session: when, minutes, intention, outcome, kind, start epoch
#   ~/.config/takumi/focus/<kind>.toml    the kinds of focus you made: name, minutes, apps, theme, phase, dnd, allow

focus_dir="$HOME/.local/state/takumi/focus"
focus_session="$focus_dir/session"
focus_before="$focus_dir/before"
focus_log="$HOME/.local/state/takumi/focus.tsv"
focus_kinds="$HOME/.config/takumi/focus"
focus_run="${XDG_RUNTIME_DIR:-$focus_dir}/takumi-focus"
focus_dnd="$HOME/.local/state/takumi/dnd"
focus_lengths="25 50 90"
focus_max=480   # minutes: a working day is the longest session

# --- The session ---

focus_fields="state intention kind minutes started ends left focused resumed timer quiet ended"
focus_clear_fields() { local k; for k in $focus_fields; do printf -v "f_$k" '%s' ""; done; }
# focus_load: f_<field> from the session; false when there is none.
focus_load() {
  local k v
  focus_clear_fields
  [[ -f "$focus_session" ]] || return 1
  while IFS='=' read -r k v; do
    case " $focus_fields " in *" $k "*) printf -v "f_$k" '%s' "$v" ;; esac
  done < "$focus_session"
  [[ -n "$f_state" ]]
}
# focus_save: the f_<field> values as the session, and its copy for the mode.
focus_save() {
  local k v tmp
  mkdir -p "$focus_dir"
  tmp="$focus_session.$$"
  for k in $focus_fields; do
    v=$(eval "printf '%s' \"\${f_$k}\"")
    [[ -n "$v" ]] && printf '%s=%s\n' "$k" "$v"
  done > "$tmp"
  mv "$tmp" "$focus_session"
  mkdir -p "${focus_run%/*}" 2>/dev/null && cp "$focus_session" "$focus_run" 2>/dev/null || true
}
focus_forget() { rm -f "$focus_session" "$focus_run" "$focus_before" "$focus_dir/dnd-before" "$focus_dir/dnd-ours"; }

# focus_line <text>: one line, no tabs or control characters, at most 200 characters.
focus_line() {
  local s
  s=$(printf '%s' "$1" | tr '\t\n\r' '   ' | tr -d '\000-\010\013\014\016-\037\177' | sed 's/^ *//; s/ *$//')
  printf '%s' "${s:0:200}"
}

# focus_minutes <word>: a length in minutes, from "50", "50m", "50 min", "1h", "1h30" or "90min"; false when it is not one.
focus_minutes() {
  local w h m
  w=$(printf '%s' "$1" | tr '[:upper:]' '[:lower:]' | tr -d ' ')
  w=${w%s}; w=${w%utes}; w=${w%ute}; w=${w%in}; w=${w%m}
  if [[ "$w" =~ ^[0-9]+$ ]]; then m=$((10#$w))
  elif [[ "$w" =~ ^([0-9]+)(h|hr|hour|hours)([0-9]*)$ ]]; then h=${BASH_REMATCH[1]}; m=$((10#$h * 60 + 10#${BASH_REMATCH[3]:-0}))
  else return 1; fi
  (( m >= 1 && m <= focus_max )) || return 1
  printf '%s' "$m"
}

# focus_timer_text: what the session's timer says in Today and in the timer's own rows.
focus_timer_text() {
  if [[ "$f_quiet" == yes ]]; then words "Do not disturb"
  elif [[ -n "$f_intention" ]]; then words "Focus · {what}" what="$f_intention"
  else words "Focus"; fi
}

# focus_timer_alive: the session's timer is still in reminders.tsv (takumi timer stop takes it away).
focus_timer_alive() { [[ -n "$f_timer" && -n "$(remind_get "$f_timer")" ]]; }

# --- What a session changes, and putting it back ---

focus_theme_now() { head -n 1 "$HOME/.config/takumi/theme" 2>/dev/null || true; }
focus_phase_now() {
  local p
  p=$(sed -n '/^\[override\]/,/^\[/{s/^phase *= *"\([a-z]*\)".*/\1/p;}' "$HOME/.config/takumi/phase.toml" 2>/dev/null | tail -n 1)
  printf '%s' "${p:-auto}"
}
focus_dnd_refresh() { command -v qs >/dev/null && qs -c takumi ipc --any-display call notices dnd >/dev/null 2>&1 || true; }
focus_before_get() { sed -n "s/^$1=//p" "$focus_before" 2>/dev/null | tail -n 1; }

# focus_apply <dnd yes|no> <theme> <phase> <allow names, one a line>: does what the session asks and notes in
# `before` what was there, so focus_restore puts back exactly that.
focus_apply() {
  local dnd=$1 theme=$2 phase=$3 allow=$4 was_dnd=off
  mkdir -p "$focus_dir"
  [[ -e "$focus_dnd" ]] && was_dnd=on
  : > "$focus_before"
  if [[ "$dnd" == yes ]]; then
    [[ $was_dnd == on ]] && cp "$focus_dnd" "$focus_dir/dnd-before"
    # The flag file's lines name who still gets through: the shell lets a message from that app, or whose
    # title names that person, past do not disturb (shell/Sources/CoreState.qml, letsThrough).
    mkdir -p "${focus_dnd%/*}"
    { printf '# Do not disturb, set by Focus until %s (docs/focus.md). Who still gets through:\n' "$(clock_hm "${f_ends:-$(clock_now)}")"
      while IFS= read -r a; do a=$(focus_line "$a"); [[ -n "$a" ]] && printf 'allow\t%s\n' "$a"; done <<< "$allow"
    } > "$focus_dnd"
    cp "$focus_dnd" "$focus_dir/dnd-ours"
    printf 'dnd=%s\n' "$was_dnd" >> "$focus_before"
    focus_dnd_refresh
  fi
  if [[ -n "$theme" && "$theme" != "$(focus_theme_now)" ]]; then
    printf 'theme=%s\ntheme_set=%s\n' "$(focus_theme_now)" "$theme" >> "$focus_before"
    takumi theme set "$theme" >/dev/null 2>&1 || true
  fi
  if [[ -n "$phase" && "$phase" != "$(focus_phase_now)" ]]; then
    printf 'phase=%s\nphase_set=%s\n' "$(focus_phase_now)" "$phase" >> "$focus_before"
    takumi phase set "$phase" >/dev/null 2>&1 || true
  fi
}

# focus_restore: puts back what the session changed, each only while it is still as the session left it: a
# change you made yourself during the session is yours, and stays.
focus_restore() {
  local was
  [[ -f "$focus_before" ]] || return 0
  was=$(focus_before_get dnd)
  if [[ -n "$was" ]] && [[ -e "$focus_dnd" ]] && cmp -s "$focus_dnd" "$focus_dir/dnd-ours"; then
    if [[ "$was" == on && -f "$focus_dir/dnd-before" ]]; then cp "$focus_dir/dnd-before" "$focus_dnd"
    elif [[ "$was" == on ]]; then : > "$focus_dnd"
    else rm -f "$focus_dnd"; fi
    focus_dnd_refresh
  fi
  was=$(focus_before_get theme)
  if [[ -n "$was" && "$(focus_theme_now)" == "$(focus_before_get theme_set)" ]]; then takumi theme set "$was" >/dev/null 2>&1 || true; fi
  was=$(focus_before_get phase)
  if [[ -n "$was" && "$(focus_phase_now)" == "$(focus_before_get phase_set)" ]]; then takumi phase set "$was" >/dev/null 2>&1 || true; fi
  rm -f "$focus_before" "$focus_dir/dnd-before" "$focus_dir/dnd-ours"
}

# focus_open_apps <desktop ids, one a line>: the apps, on a workspace of their own: the empty one niri keeps at
# the end of the screen you are on. Without niri they open where they would.
focus_open_apps() {
  local list=$1 id path ws idx
  [[ -n "${list//[[:space:]]/}" ]] || return 0
  if command -v niri >/dev/null && ws=$(niri msg --json workspaces 2>/dev/null); then
    idx=$(jq -r '(map(select(.is_focused)) | .[0].output // "") as $o
      | map(select(.output == $o and .active_window_id == null)) | sort_by(.idx) | last | .idx // empty' <<< "$ws" 2>/dev/null || true)
    [[ -n "$idx" ]] && niri msg action focus-workspace "$idx" >/dev/null 2>&1 || true
  fi
  while IFS= read -r id; do
    [[ -n "$id" ]] || continue
    path=$(apps_path "$id") || continue
    gio launch "$path" >/dev/null 2>&1 &
  done <<< "$list"
  wait 2>/dev/null || true
}

# --- Kinds: ~/.config/takumi/focus/<slug>.toml ---

# focus_slug <name>: its file's name: "Deep work" is deep-work. A name with no Latin letters or digits ("執筆")
# is kind-<its checksum>, the same every time, so it still has a file of its own.
focus_slug() {
  local s
  s=$(printf '%s' "$1" | LC_ALL=C tr '[:upper:]' '[:lower:]' | LC_ALL=C sed 's/[^a-z0-9]\{1,\}/-/g; s/^-//; s/-$//')
  [[ -n "$s" || -z "$1" ]] || s="kind-$(printf '%s' "$1" | cksum | cut -d' ' -f1)"
  printf '%s' "$s"
}
# focus_kind_file <name>: the kind's file, found by its name in any case: its slug's file, else the file whose
# name = line says it (one written by hand, or under an older slug); false when there is none.
focus_kind_file() {
  local f s want
  [[ -n "$1" ]] || return 1
  s=$(focus_slug "$1")
  f="$focus_kinds/$s.toml"
  [[ -f "$f" ]] && { printf '%s' "$f"; return 0; }
  want=$(focus_line "$1" | tr '[:upper:]' '[:lower:]')
  for f in "$focus_kinds"/*.toml; do
    [[ -f "$f" ]] || continue
    [[ "$(focus_kind_get "$f" name | tr '[:upper:]' '[:lower:]')" == "$want" ]] && { printf '%s' "$f"; return 0; }
  done
  return 1
}
# focus_kind_get <file> <key>: a string, number or true/false, without its quotes.
focus_kind_get() { sed -n "s/^$2[[:space:]]*=[[:space:]]*\"\{0,1\}\([^\"]*\)\"\{0,1\}[[:space:]]*\$/\1/p" "$1" | head -n 1; }
# focus_kind_list <file> <key>: an array's strings, one a line.
focus_kind_list() { sed -n "s/^$2[[:space:]]*=[[:space:]]*\[\(.*\)\][[:space:]]*\$/\1/p" "$1" | head -n 1 | grep -oE '"[^"]*"' | tr -d '"' || true; }
focus_toml_str() { printf '"%s"' "$(focus_line "$1" | tr -d '"\\')"; }
focus_toml_list() {  # <items, one a line>
  local out="" i
  while IFS= read -r i; do i=$(focus_line "$i" | tr -d '"\\'); [[ -n "$i" ]] && out+="${out:+, }\"$i\""; done <<< "$1"
  printf '[%s]' "$out"
}
# focus_kinds_json: every kind, as the window and the Palette show them: the app names from their entries.
focus_kinds_json() {
  local f name apps a allow
  [[ -d "$focus_kinds" ]] || { echo '[]'; return 0; }
  for f in "$focus_kinds"/*.toml; do
    [[ -f "$f" ]] || continue
    name=$(focus_kind_get "$f" name); [[ -n "$name" ]] || continue
    apps=$(focus_kind_list "$f" apps | while IFS= read -r a; do [[ -n "$a" ]] && printf '%s\t%s\n' "$a" "$(apps_name "$a")"; done)
    allow=$(focus_kind_list "$f" allow)
    jq -cn --arg name "$name" --arg m "$(focus_kind_get "$f" minutes)" --arg theme "$(focus_kind_get "$f" theme)" \
      --arg phase "$(focus_kind_get "$f" phase)" --arg dnd "$(focus_kind_get "$f" dnd)" --arg apps "$apps" --arg allow "$allow" \
      '{name: $name, minutes: (($m | tonumber? // 25)), theme: $theme, phase: $phase, dnd: ($dnd != "false"),
        apps: ($apps | split("\n") | map(select(. != "") | split("\t") | {id: .[0], name: (.[1] // .[0])})),
        allow: ($allow | split("\n") | map(select(. != "")))}'
  done | jq -sc 'sort_by(.name | ascii_downcase)'
}

# --- The record: focus.tsv ---

# focus_record <started> <minutes> <intention> <kind>: one line for a session that ended.
focus_record() {
  mkdir -p "${focus_log%/*}"
  printf '%s\t%s\t%s\t\t%s\t%s\n' "$(clock_date "$1" '+%Y-%m-%d %H:%M')" "$2" "$(focus_line "$3")" "$(focus_line "$4")" "$1" >> "$focus_log"
}
# focus_outcome <started> <outcome>: the outcome of the session that started then.
focus_outcome() {
  [[ -f "$focus_log" ]] || return 1
  OUT=$(focus_line "$2") awk -F '\t' -v s="$1" 'BEGIN { OFS = "\t" } $6 == s { $4 = ENVIRON["OUT"] } { print }' "$focus_log" > "$focus_log.$$" &&
    mv "$focus_log.$$" "$focus_log"
}

# focus_week_json: this week, Monday to Sunday, minutes a day; the total and how many sessions; the last three
# sessions with what they did.
focus_week_json() {
  local today noon dow monday i day days=""
  today=$(clock_today)
  noon=$(clock_epoch "$today 12:00")
  dow=$(clock_date "$noon" +%u)
  monday=$(( noon - (dow - 1) * 86400 ))
  for (( i = 0; i < 7; i++ )); do
    day=$(clock_date $(( monday + i * 86400 )) +%Y-%m-%d)
    days+="$day $(LC_ALL=C clock_date $(( monday + i * 86400 )) +%a)"$'\n'   # in English: the window says it in the language
  done
  { [[ -f "$focus_log" ]] && cat "$focus_log"; true; } | jq -R -s -c --arg days "$days" --arg today "$today" '
    (split("\n") | map(select(. != "") | split("\t") | select(length >= 3)
      | {when: .[0], day: .[0][0:10], minutes: ([(.[1] | tonumber? // 0), 1] | max), intention: (.[2] // ""), outcome: (.[3] // ""), kind: (.[4] // "")})) as $rows
    | ($days | split("\n") | map(select(. != "") | split(" ") | {day: .[0], name: .[1], today: (.[0] == $today)}
        | . as $d | . + {minutes: ([$rows[] | select(.day == $d.day) | .minutes] | add // 0)})) as $week
    | {days: $week, total: ([$week[].minutes] | add // 0), today: $today,
       sessions: ([$rows[] | select(.day >= $week[0].day and .day <= $week[-1].day)] | length),
       recent: ($rows | reverse | .[0:3])}'
}

# --- Now: the session as the window and the Palette read it ---

# focus_settle: a session whose timer went without Focus hearing (takumi timer stop, a restart) ends now.
focus_settle() {
  focus_load || return 0
  [[ "$f_state" == running ]] || return 0
  focus_timer_alive && return 0
  if (( $(clock_now) >= f_ends )); then focus_finish "done" quietly; else focus_finish early; fi
}

# focus_finish <done|early> [quietly]: the session ends: its time counted, what it changed put back, a line in
# focus.tsv, and it waits for "What did you get done?". A quiet hour ends without a line or a question.
focus_finish() {
  local how=$1 now upto mins said
  focus_load || return 1
  now=$(clock_now)
  if [[ "$f_state" == running ]]; then
    upto=$now; (( upto > f_ends )) && upto=$f_ends
    f_focused=$(( ${f_focused:-0} + upto - ${f_resumed:-$upto} ))
    (( f_focused >= 0 )) || f_focused=0
    if focus_timer_alive; then remind_unschedule "$f_timer" timer; remind_drop "$f_timer"; fi
  fi
  focus_restore
  # Whole minutes, and at least one: a session ended in its first seconds is still a session, and the week, Lately
  # and the end page all say the same "1 min".
  mins=$(( (${f_focused:-0} + 30) / 60 )); (( mins >= 1 )) || mins=1
  if [[ "$f_quiet" == yes ]]; then
    focus_forget
    if [[ "$how" == early ]]; then words -v said "Do not disturb is off, after {length}" length="$(clock_length $(( mins * 60 )))"
    else words -v said "Do not disturb is off"; fi
    [[ "${2:-}" == quietly ]] || takumi notice bell "$said" >/dev/null 2>&1 || true
    printf '%s\n' "$said"
    return 0
  fi
  focus_record "$f_started" "$mins" "$f_intention" "$f_kind"
  f_state=ended; f_ended=$now; f_timer=""; f_left=""
  f_focused=$(( mins * 60 ))
  focus_save
  if [[ "$how" == "done" ]]; then
    words -v said "{length} of focus" length="$(clock_length $(( mins * 60 )))"
  else
    words -v said "Ended after {spent} of {length}" spent="$(clock_length $(( mins * 60 )))" length="$(clock_length $(( f_minutes * 60 )))"
  fi
  printf '%s\n' "$said"
}

# focus_start <minutes> <intention> <kind file or ""> <quiet yes|no>: the session begins: its timer (the Core at
# rest shows what is left), do not disturb as the kind asks, its look and its apps. focus_why says why not; returns
# 4 while another session runs, 1 when systemd would not keep the timer.
focus_why=""
focus_start() {
  local mins=$1 intention kind_file=$3 quiet=$4 now dnd=yes theme="" phase="" allow="" apps="" kind=""
  intention=$(focus_line "$2")
  if focus_load; then
    case "$f_state" in
      running|paused) words -v focus_why "Focus is already on. End it before starting another"; return 4 ;;
      *) focus_forget ;;   # one that waited for its outcome: its line in focus.tsv stays as it is
    esac
  fi
  if [[ -n "$kind_file" ]]; then
    kind=$(focus_kind_get "$kind_file" name)
    [[ "$(focus_kind_get "$kind_file" dnd)" == false ]] && dnd=no
    theme=$(focus_kind_get "$kind_file" theme); phase=$(focus_kind_get "$kind_file" phase)
    allow=$(focus_kind_list "$kind_file" allow); apps=$(focus_kind_list "$kind_file" apps)
  fi
  now=$(clock_now)
  focus_clear_fields
  f_state=running; f_intention=$intention; f_kind=$kind; f_minutes=$mins; f_started=$now
  f_ends=$(( now + mins * 60 )); f_focused=0; f_resumed=$now
  [[ "$quiet" == yes ]] && f_quiet=yes
  f_timer=$(remind_add timer "$f_ends" "$(focus_timer_text)") || { words -v focus_why "The session could not start: systemd did not take its timer"; return 1; }
  focus_save
  focus_apply "$dnd" "$theme" "$phase" "$allow"
  focus_open_apps "$apps"
  return 0
}

# focus_pause / focus_resume: the time stops, and starts again where it stopped. The timer goes while paused.
focus_pause() {
  local now
  focus_load && [[ "$f_state" == running ]] || { words -v focus_why "Focus is not running"; return 4; }
  now=$(clock_now)
  f_left=$(( f_ends - now )); (( f_left > 0 )) || f_left=0
  f_focused=$(( ${f_focused:-0} + now - f_resumed )); f_resumed=""; f_ends=""
  if focus_timer_alive; then remind_unschedule "$f_timer" timer; remind_drop "$f_timer"; fi
  f_timer=""; f_state=paused
  focus_save
}
focus_resume() {
  local now
  focus_load && [[ "$f_state" == paused ]] || { words -v focus_why "Focus is not paused"; return 4; }
  now=$(clock_now)
  f_ends=$(( now + ${f_left:-0} )); f_resumed=$now; f_left=""; f_state=running
  f_timer=$(remind_add timer "$f_ends" "$(focus_timer_text)") || { words -v focus_why "Focus could not go on: systemd did not take its timer"; return 1; }
  focus_save
}

# focus_ring: the end, as it is heard: a soft sound and a message that waits, whose press opens the window on
# "What did you get done?". Run by takumi focus ring, when the session's timer comes.
focus_ring() {
  local f="/usr/share/sounds/freedesktop/stereo/complete.oga" title act wait=()
  command -v timeout >/dev/null && wait=(timeout 300)
  if [[ -f "$f" ]] && command -v pw-play >/dev/null; then (pw-play "$f" >/dev/null 2>&1 &); fi
  if [[ -n "$f_intention" ]]; then words -v title "Time is up: {what}" what="$f_intention"; else words -v title "Time is up"; fi
  if command -v notify-send >/dev/null; then
    act=$(${wait[@]+"${wait[@]}"} notify-send -a Focus -u critical -i takumi-focus -A "default=$(words "Write what you did")" \
      "$title" "$(words "{length} of focus · what did you get done?" length="$(clock_length $(( f_focused > 0 ? f_focused : 60 )))")" 2>/dev/null || true)
    [[ "$act" == default ]] && { takumi focus open >/dev/null 2>&1 || true; }
    return 0
  fi
  takumi notice clock "$title" "what did you get done?" -1 10 >/dev/null 2>&1 || true
}

# focus_state_json: the session now, for the window: none, running, paused or ended (waiting for its outcome).
focus_state_json() {
  local engine="" who=""
  focus_settle >/dev/null 2>&1 || true
  if ! focus_load; then jq -cn --arg now "$(clock_now)" '{state: "none", now: ($now | tonumber)}'; return 0; fi
  # Only a session waiting for its outcome needs to know whether the assistant can draft it.
  if [[ "$f_state" == ended ]] && declare -F intent_engine >/dev/null; then
    engine=$(intent_engine)
    if [[ -n "$engine" ]] && intent_ready "$engine" >/dev/null 2>&1; then who=$(intent_provider "$engine"); fi
  fi
  jq -cn --arg state "$f_state" --arg intention "$f_intention" --arg kind "$f_kind" --arg minutes "${f_minutes:-0}" \
    --arg started "${f_started:-0}" --arg ends "${f_ends:-0}" --arg left "${f_left:-0}" --arg focused "${f_focused:-0}" \
    --arg resumed "${f_resumed:-0}" --arg ended "${f_ended:-0}" --arg quiet "$f_quiet" --arg now "$(clock_now)" --arg who "$who" \
    --arg dnd "$([[ -e "$focus_dnd" ]] && echo on || echo off)" \
    --arg allow "$(sed -n 's/^allow	//p' "$focus_dnd" 2>/dev/null || true)" '
    {state: $state, intention: $intention, kind: $kind, quiet: ($quiet == "yes"), assistant: $who,
     minutes: ($minutes | tonumber), started: ($started | tonumber), ends: ($ends | tonumber), left: ($left | tonumber),
     focused: ($focused | tonumber), resumed: ($resumed | tonumber), ended: ($ended | tonumber), now: ($now | tonumber),
     dnd: ($dnd == "on"), allow: ($allow | split("\n") | map(select(. != "")))}'
}

# --- The draft: what the assistant makes of a session ---

# focus_activity <from> <to>: the apps and window titles in front during the session, from Earlier's own reading
# of its app history (takumi earlier day): "<minutes> min · <app> · <title>" a line, longest first, at most 20.
focus_activity() {
  local from=$1 to=$2 d1 d2 days d
  d1=$(clock_date "$from" +%Y-%m-%d); d2=$(clock_date "$to" +%Y-%m-%d)
  days=$d1; [[ "$d2" != "$d1" ]] && days="$d1 $d2"
  for d in $days; do takumi earlier day "$d" 2>/dev/null || true; done | jq -r --argjson a "$from" --argjson b "$to" '
    .moments[]? | select(.kind == "app" and .end > $a and .t < $b)
    | {app: (.detail // "" | split(" · ") | .[0]), title: (.title // ""),
       min: ((([.end, $b] | min) - ([.t, $a] | max)) / 60 | ceil)}
    | select(.min > 0) | "\(.min)\t\(.app)\t\(.title)"' 2>/dev/null |
    awk -F '\t' '{ k = $2 "\t" $3; m[k] += $1 } END { for (k in m) printf "%d\t%s\n", m[k], k }' | sort -t "$(printf '\t')" -k1,1nr | head -n 20 |
    awk -F '\t' '{ printf "%s min · %s · %s\n", $1, $2, $3 }'
}

focus_draft_prompt() {
  cat <<'PROMPT'
You write the one-line note a person keeps after a focus session on their computer. You get what they meant to
focus on and the apps and window titles that were in front during the session. Answer with one line of at most
14 words, in the first person and the past tense, saying what they got done, in plain words. No quotes, no
emoji, no preamble, no guessing beyond what the titles show. If the titles show nothing useful, say what they
worked on from the intention alone.
PROMPT
}

# focus_draft: one line from the assistant, for the session waiting for its outcome; intent_why says why not.
focus_draft() {
  local engine key model act base
  focus_load && [[ "$f_state" == ended ]] || { words -v intent_why "No session is waiting for what you did"; return 4; }
  engine=$(intent_engine)
  intent_ready "$engine" || return $?
  act=$(focus_activity "$f_started" "${f_ended:-$(clock_now)}")
  intent_begin
  focus_draft_prompt > "$intent_tmp/system.txt"
  {
    printf 'Intention: %s\n' "${f_intention:-(none written)}"
    printf 'Minutes focused: %s\n' $(( (${f_focused:-0} + 30) / 60 ))
    if [[ -n "$act" ]]; then printf 'In front during the session:\n%s\n' "$act"; else printf 'No app history for the session.\n'; fi
  } > "$intent_tmp/request"
  intent_text=""
  if [[ "$engine" == claude ]]; then
    intent_claude "$intent_tmp/request" -p --output-format json --tools "" --system-prompt-file "$intent_tmp/system.txt" \
      --no-session-persistence --strict-mcp-config || return $?
  else
    key=$(intent_key "$engine") || { intent_ready "$engine"; return $?; }
    model=$(intent_model)
    if [[ "$engine" == anthropic ]]; then
      # Thinking counts toward max_tokens and cannot be turned off on the newest models, so one line needs far more
      # room than its words. Haiku 4.5 takes no effort.
      jq -cn --arg model "$model" --rawfile s "$intent_tmp/system.txt" --rawfile u "$intent_tmp/request" \
        '{model: $model, max_tokens: 16000, system: $s, messages: [{role: "user", content: $u}]}
         + (if $model | startswith("claude-haiku-4") then {} else {output_config: {effort: "low"}} end)' > "$intent_tmp/body.json"
      intent_request "x-api-key: $key" POST https://api.anthropic.com/v1/messages "$intent_tmp/body.json" \
        -H "content-type: application/json" -H "anthropic-version: 2026-10-21"
      [[ "$intent_status" == 200 ]] || { intent_trouble "$engine"; return $?; }
      # A cut or declined answer is not a line to offer.
      case "$(jq -r '.stop_reason // ""' "$intent_tmp/answer" 2>/dev/null || true)" in
        refusal) words -v intent_why "The model declined that request."; return 6 ;;
        max_tokens | model_context_window_exceeded) words -v intent_why "The model's answer was cut short."; return 1 ;;
      esac
      intent_text=$(jq -r '[.content[]? | select(.type == "text") | .text] | join(" ")' "$intent_tmp/answer" 2>/dev/null || true)
    else
      base=$(intent_get endpoint); base=${base:-https://api.openai.com/v1}
      jq -cn --arg model "$model" --rawfile s "$intent_tmp/system.txt" --rawfile u "$intent_tmp/request" \
        '{model: $model, messages: [{role: "system", content: $s}, {role: "user", content: $u}]}' > "$intent_tmp/body.json"
      intent_request "Authorization: Bearer $key" POST "${base%/}/chat/completions" "$intent_tmp/body.json" -H "content-type: application/json"
      [[ "$intent_status" == 200 ]] || { intent_trouble "$engine"; return $?; }
      intent_text=$(jq -r '.choices[0].message.content // "" | if type == "string" then . else ([.[]? | .text? // empty] | join(" ")) end' "$intent_tmp/answer" 2>/dev/null || true)
    fi
  fi
  intent_text=$(intent_say "$intent_text" | sed 's/^"//; s/"$//')
  intent_text=$(focus_line "$intent_text")
  [[ -n "$intent_text" ]] || { words -v intent_why "{who} sent no words back" who="$(intent_provider "$engine")"; return 1; }
  intent_log "$(jq -cn --arg i "$f_intention" '{focus_draft: $i}')"
  return 0
}
