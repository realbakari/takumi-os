#!/usr/bin/env bash
# The Horizon: today as the line the Sky draws (shell/Sky/Horizon.qml, docs/earlier.md "The Horizon"), and the desk
# as it was at a moment. Sourced after lib/earlier.sh by commands/earlier/{horizon,desks,reopen,record}, never run;
# bash 3.2 (test/horizon runs it on macOS with a fake niri).
#
# Two readings, kept apart on purpose. The line gets app names and minutes, never a window's title: the Sky is what
# anyone passing the screen sees. Titles are read only when you go back to a moment (takumi earlier desks), and the
# shell lets them go again when you leave it.

horizon_desks="$HOME/.local/state/takumi/desks.jsonl"

# --- How the windows stood ---

# horizon_desk <focused window JSON>: the windows on the workspace in front now, one JSON object:
# {t, w: [{app, title, col, row, wide, tall, float, front}]}. wide and tall are the shares of the screen niri would
# give them back at (its set-column-width: the gap counted once more on both sides). A private browser
# window is left out: opening it again would open an ordinary one.
horizon_desk() {
  local windows screen
  windows=$(niri msg --json windows 2>/dev/null) || return 0
  screen=$(niri msg --json focused-output 2>/dev/null) || screen='{}'
  jq -cn --argjson w "${windows:-[]}" --argjson o "${screen:-null}" --argjson t "$(earlier_now)" '
    ($o.logical.width // 0) as $sw | ($o.logical.height // 0) as $sh
    | def share($a; $b): if $b > 10 then ([1, ($a + 10) / ($b - 10)] | min | . * 1000 | round / 1000) else 0 end;
    ($w | if type == "array" then . else [] end) as $w
    | (first($w[] | select(.is_focused == true)) // null) as $front
    | if $front == null then empty else
      {t: $t, w: ([$w[] | select(.workspace_id == $front.workspace_id and (.app_id // "") != "")
        | (.title // "" | gsub("[\t\r\n]"; " ") | .[0:200]) as $title
        | select($title | test("Private [Bb]rowsing|Incognito|InPrivate") | not)
        | (.layout.pos_in_scrolling_layout // null) as $p | (.layout.tile_size // [0, 0]) as $size
        | {app: .app_id, title: $title, col: ($p[0] // 0), row: ($p[1] // 0),
           wide: share($size[0]; $sw), tall: share($size[1]; $sh), float: (.is_floating == true), front: (.id == $front.id)}]
        | sort_by([.float, .col, .row]))} end' 2>/dev/null || true
}
# horizon_note: write how the windows stand, when that changed since the last line. The recorder calls it each minute.
horizon_note() {
  local now last=""
  now=$(horizon_desk); [[ -n "$now" ]] || return 0
  [[ -s "$horizon_desks" ]] && last=$(tail -n 1 "$horizon_desks")
  [[ -n "$last" ]] && jq -en --argjson a "$now" --argjson b "$last" '$a.w == $b.w' >/dev/null 2>&1 && return 0
  printf '%s\n' "$now" >> "$horizon_desks"
}

# --- Where the day went, by workspace ---

# horizon_tally <workspaces JSON>: one more minute today on the workspace in use, in ~/.local/state/takumi/work-today.json:
# {day, m: {key: minutes}}. A named workspace is "n:<name>"; one without a name is "i:<id>@<niri's socket>", since niri
# gives ids anew each time it starts. Only today's are kept: a new day starts the file afresh. The recorder calls it
# with the same rules as app history (nothing while locked or off), and shell/Core/Work.qml reads it.
horizon_today="$HOME/.local/state/takumi/work-today.json"
horizon_tally() {
  local key old='{}' day sock=${NIRI_SOCKET:-}
  key=$(jq -r --arg s "${sock##*/}" 'first(.[] | select(.is_focused == true)) | if (.name // "") != "" then "n:" + .name else "i:" + (.id | tostring) + "@" + $s end' <<< "$1" 2>/dev/null) || return 0
  [[ -n "$key" ]] || return 0
  day=$(earlier_fmt "$(earlier_now)" %Y-%m-%d)
  [[ ! -s "$horizon_today" ]] || old=$(cat "$horizon_today")
  jq -cn --arg o "$old" --arg d "$day" --arg k "$key" '(($o | fromjson?) // {}) as $o
    | (if $o.day == $d and ($o.m | type) == "object" then $o.m else {} end) as $m | {day: $d, m: ($m + {($k): (($m[$k] // 0) + 1)})}' \
    > "$horizon_today.new" 2>/dev/null && mv "$horizon_today.new" "$horizon_today"
}
horizon_prune() {
  [[ -f "$horizon_desks" ]] || return 0
  jq -cR --argjson cut $(( $(earlier_now) - earlier_keep_days * 86400 )) 'fromjson? | select(.t >= $cut)' "$horizon_desks" > "$horizon_desks.new" &&
    mv "$horizon_desks.new" "$horizon_desks"
}

# horizon_apps: names an app by its window: named($app; $title) is {id, name, icon}. Takumi's own windows share one
# app id and are told apart by their title, as Earlier does. Needs $apps.
# shellcheck disable=SC2016
horizon_jq_named="$earlier_jq_apps"'
  def named($app; $title):
    (if $app == "org.quickshell" and $title != "" then
       first($apps[] | select((.id | startswith("takumi-")) and .name == $title)) // {id: $app, name: "Takumi"}
     elif $app == "org.quickshell" then {id: $app, name: "Takumi"}
     else app_find($app) end) as $f
    | {id: ($f.id // $app), name: ($f.name // ($app | split(".") | last)), icon: ($f.icon // $app)};'

# --- What the day was spent on ---

# horizon_work <start> <end>: the stretches of the day, each an app and the minutes it was in front, one JSON array:
# [{t, end, minutes, id, name, icon}]. A quarter of an hour belongs to the app most in front in it; quarters of the
# same app join, and one quarter of something else between two of the same app does not break them. Under five
# minutes is not a stretch. minutes counts that app alone, so a stretch never claims more than was noted.
horizon_work() {
  if ! earlier_apps_on || [[ ! -s "$earlier_activity" ]]; then echo '[]'; return 0; fi
  local apps; apps=$(earlier_apps_json); [[ -n "$apps" ]] || apps='[]'
  awk -F'\t' -v a="$1" -v b="$2" 'NF >= 2 && $1 ~ /^[0-9]+$/ && $1 >= a && $1 < b { print $1 "\t" $2 "\t" ($2 == "org.quickshell" ? $3 : "") }' "$earlier_activity" |
    jq -R -s -c --argjson a "$1" --argjson apps "$apps" "$horizon_jq_named"'
      [split("\n")[] | select(. != "") | split("\t") | {t: (.[0] | tonumber), key: (.[1] + "\t" + (.[2] // ""))}] as $all
      | ([$all[].key] | unique | map({key: ., value: (split("\t") | named(.[0]; .[1]))}) | from_entries) as $who
      | [$all[] | . + {who: $who[.key]}]
      | group_by((.t - $a) / 900 | floor)
      | map((group_by(.who.id) | max_by(length)) as $most
          | {slot: ((.[0].t - $a) / 900 | floor), who: $most[0].who, t: .[0].t, end: (.[-1].t + 60), all: .})
      | . as $q | [range(length) | . as $i | $q[$i]
          | if $i > 0 and $i < ($q | length) - 1 and $q[$i - 1].who.id == $q[$i + 1].who.id
               and $q[$i - 1].slot == .slot - 1 and $q[$i + 1].slot == .slot + 1 then .who = $q[$i - 1].who else . end]
      | reduce .[] as $s ([]; if length > 0 and .[-1].who.id == $s.who.id and $s.t - .[-1].end <= 1200
          then .[-1].end = $s.end | .[-1].all += $s.all else . + [$s] end)
      | map(.who.id as $id | (.all | map(select(.who.id == $id))) as $mine
          | {t: ($mine[0].t), end: ($mine[-1].t + 60), minutes: ($mine | length)} + .who)
      | map(select(.minutes >= 5))' 2>/dev/null || echo '[]'
}
# horizon_minutes <start> <end>: the minutes anything was in front.
horizon_minutes() {
  if ! earlier_apps_on || [[ ! -s "$earlier_activity" ]]; then echo 0; return 0; fi
  awk -F'\t' -v a="$1" -v b="$2" '$1 >= a && $1 < b { n++ } END { print n + 0 }' "$earlier_activity"
}

# --- What was changed for you ---

# horizon_title <takumi line>: what a command does, from its ABOUT block: its title ("Do not disturb"), or its summary,
# whole, so that it is found in every language (the shell says it up to its first pause, Look/Undo.js), or its own words.
horizon_title() {
  local g n d f title="" places=${TAKUMI_COMMANDS:-}
  read -r _ g n _ <<< "$1 "
  [[ "$g" =~ ^[a-z][a-z0-9-]*$ ]] || { printf '%s\n' "${1#takumi }"; return 0; }
  [[ "$n" =~ ^[a-z][a-z0-9-]*$ ]] || n=main
  for d in ${places//:/ } "$here/.." /usr/lib/takumi/commands; do
    for f in "$d/$g/$n" "$d/$g/main"; do
      [[ -f "$f" ]] || continue
      title=$(sed -n '/^ABOUT$/q; s/^title: //p' "$f" | head -n 1)
      [[ -n "$title" ]] || title=$(sed -n '/^ABOUT$/q; s/^summary: //p' "$f" | head -n 1)
      break 2
    done
  done
  printf '%s\n' "${title:-${1#takumi }}"
}
# horizon_changes <start> <end>: what Ask, Hands and your agents changed with a way back or a word on it, oldest
# first: [{t, who, ran, title, state, stays, run}]. state is left (it can be put back), undone, hand (you can, Undo
# cannot) or never; stays says what does not come back, or what you do (lib/undo.sh). run puts it back.
# A change from before every command said how it goes back is not listed: the line makes no promise about it.
horizon_changes() {
  local a=$1 b=$2 out="" one ran title
  out=$({
    if [[ -s "$earlier_asked" && -n "${undo_jq_asked:-}" ]]; then
      jq -cR 'fromjson? // empty' "$earlier_asked" 2>/dev/null | jq -sc "$undo_jq_asked" 2>/dev/null |
        jq -c --argjson a "$a" --argjson b "$b" '.[] | select(.t >= $a and .t < $b)
          | .id as $id | (.changes | map(select(.state != "none"))) as $c | select($c | length > 0)
          | (if (.left | length) > 0 then "left" elif any($c[]; .state == "undone") then "undone" elif any($c[]; .state == "never") then "never" else "hand" end) as $state
          | (first($c[] | select(.state == $state)) // $c[0]) as $f
          | {t: $f.at, who: "ask", ran: $f.ran, more: (($c | length) - 1), state: $state, stays: ($f.stays // ""),
             run: (if $state == "left" then ["takumi", "intent", "undo", "--json", $id] else null end)}' || true
    fi
    if ls "$earlier_hands"/*.jsonl >/dev/null 2>&1; then
      cat "$earlier_hands"/*.jsonl 2>/dev/null | jq -cnR --argjson a "$a" --argjson b "$b" '[inputs | fromjson? // empty | select(type == "object")]
        | (map(.undone // empty)) as $gone | .[] | select(((.t // 0) | type) == "number" and .t >= $a and .t < $b and (.status // 0) == 0)
        | select((.ran | type) == "string" and (.undo // "") != "" and .undo != "nothing")
        | (.t | tostring) as $t | (if .undo == "never" or .undo == "hand" then .undo elif any($gone[]; . == $t) then "undone" else "left" end) as $state
        | {t: (.t | floor), who: "hands", ran, said: (.act // ""), more: 0, state: $state, stays: (.stays // ""),
           run: (if $state == "left" then ["takumi", "hands", "undo", $t] else null end)}' || true
    fi
    if [[ -n "${agents_ledger:-}" && -s "$agents_ledger" ]]; then
      # Put back by the second it ran: a number would move as the agent goes on working.
      awk -F '\t' -v f="$a" -v b="$b" '
        $1 >= f && $4 == "undone" && $6 == "put back" { gone[$7] = 1 }
        $1 >= f && $1 < b && $4 == "takumi" && $7 != "" && $7 != "nothing" { t[++n] = $1; a[n] = $2; w[n] = $5; u[n] = $7; y[n] = $8 }
        END { for (i = n; i >= 1; i--) { s = (u[i] == "never" || u[i] == "hand") ? u[i] : ((t[i] "|" w[i]) in gone) ? "undone" : "left"
          printf "%s\t%s\t%s\t%s\t%s\n", t[i], a[i], w[i], s, y[i] } }' "$agents_ledger" |
        jq -Rc 'split("\t") | {t: (.[0] | tonumber), who: .[1], ran: .[2], more: 0, state: .[3], stays: (.[4] // ""),
          run: (if .[3] == "left" then ["takumi", "agent", "undo", .[0]] else null end)}' || true
    fi
  } | jq -sc 'sort_by(.t) | .[]')
  [[ -n "$out" ]] || { echo '[]'; return 0; }
  while IFS= read -r one; do
    ran=$(jq -r .ran <<< "$one"); title=$(horizon_title "takumi ${ran#takumi }")
    jq -c --arg title "$title" '. + {title: $title}' <<< "$one"
  done <<< "$out" | jq -sc .
}

# --- What is still to come today ---

# horizon_coming <now> <end> <YYYY-MM-DD>: reminders, timers and the calendar, soonest first:
# [{t, end, title, kind, allday}]. Needs lib/clock.sh and lib/calendar.sh; without them, nothing.
horizon_coming() {
  local now=$1 end=$2 day=$3
  {
    declare -F remind_json >/dev/null && { remind_json 2>/dev/null | jq -c --argjson a "$now" --argjson b "$end" \
      'select(.at >= $a and .at < $b) | {t: .at, end: .at, title: .text, kind, allday: false}' || true; }
    declare -F calendar_engine >/dev/null && command -v python3 >/dev/null && {
      { calendar_around yes | calendar_engine list --from "$day" --to "$day"; } 2>/dev/null |
        jq -c --argjson a "$now" --argjson b "$end" --argjson z "$(clock_offset 2>/dev/null || echo 0)" '
          def secs: (.[0:16] + ":00Z" | fromdateiso8601) - $z;
          .items[]? | select(.source != "reminder" and .source != "timer")
          | (.allday == true) as $all
          | {t: (if $all then $a else (.start | secs) end), end: (if $all then $a else ((.end // .start) | secs) end),
             title: (.title // ""), kind: .source, allday: $all}
          | select($all or .end > $a) | select(.t < $b)' || true; }
  } | jq -sc 'sort_by([.allday, .t])' 2>/dev/null || echo '[]'
}

# horizon_json: the whole line. from is where it starts: six in the morning, or the hour the day really began.
horizon_json() {
  local now day start end work first from
  now=$(earlier_now); day=$(earlier_ymd "$now")
  start=$(earlier_epoch "$day"); end=$(earlier_epoch "$(earlier_day_after "$day")")
  work=$(horizon_work "$start" "$end")
  first=$(jq -r '.[0].t // empty' <<< "$work"); [[ -n "$first" ]] || first=$now
  (( first <= now )) || first=$now
  from=$(( start + 6 * 3600 )); (( first >= from )) || from=$(( start + (first - start) / 3600 * 3600 ))
  jq -cn --arg day "$day" --argjson now "$now" --argjson start "$start" --argjson end "$end" --argjson from "$from" \
    --argjson work "$work" --argjson minutes "$(horizon_minutes "$start" "$end")" \
    --argjson changes "$(horizon_changes "$start" "$end")" --argjson coming "$(horizon_coming "$now" "$end" "$day")" \
    --arg history "$(earlier_apps_on && echo on || echo off)" \
    '{day: $day, now: $now, start: $start, end: $end, from: $from, history: $history, minutes: $minutes,
      work: $work, changes: $changes, coming: $coming}'
}

# horizon_desks_json [epoch]: a day's desks (today's) with every window named, for going back: [{t, w: [{app, title, name, icon, …}]}].
horizon_desks_json() {
  local start end apps
  if ! earlier_apps_on || [[ ! -s "$horizon_desks" ]]; then echo '[]'; return 0; fi
  start=$(earlier_epoch "$(earlier_ymd "${1:-$(earlier_now)}")"); end=$(( ${1:-$(earlier_now)} + 60 ))
  apps=$(earlier_apps_json); [[ -n "$apps" ]] || apps='[]'
  jq -cR --argjson a "$start" --argjson b "$end" 'fromjson? | select(.t >= $a and .t < $b)' "$horizon_desks" |
    jq -sc --argjson apps "$apps" "$horizon_jq_named"' map(.w |= map(. + named(.app; .title)))'
}
