# shellcheck shell=bash
# What is left of a coding agent's own limits, in words. Sourced after lib/agents.sh and lib/clock.sh by
# commands/agent/{limits,statusline} and lib/readings.sh; runs on bash 3.2 with jq. The figures are read by
# lib/workshop/limits.py. See docs/workshop.md, "Limits".
limits_dir="$agents_state/limits"

# limits_keep <what Claude Code sent>: its two windows, kept whole or not at all. 1 when it said nothing of them (no
# plan with limits, or no answer yet): what was kept before stays.
limits_keep() {
  local out new
  out=$(jq -ce --argjson now "$(agents_now)" '.rate_limits | objects
    | [({five_hour: 300, seven_day: 10080} | to_entries[]) as $w | .[$w.key] | objects | select(.used_percentage | type == "number")
       | {minutes: $w.value, used: .used_percentage, resets: ((.resets_at | numbers) // 0)}]
    | select(length > 0) | {at: $now, windows: .}' <<< "$1" 2>/dev/null) || return 1
  mkdir -p "$limits_dir" 2>/dev/null || return 1
  new="$limits_dir/.claude.$$"
  { (umask 077; printf '%s\n' "$out" > "$new") && mv "$new" "$limits_dir/claude.json"; } 2>/dev/null
}

# limits_span <minutes>: what a window is called.
limits_span() {
  case "$1" in
    10080) words "weekly limit" ;;
    1440) words "daily limit" ;;
    *) if (( $1 % 1440 == 0 )); then words "{n}-day limit" n=$(( $1 / 1440 )); elif (( $1 >= 60 )); then words "{n}-hour limit" n=$(( ($1 + 30) / 60 )); else words "{n}-minute limit" n="$1"; fi ;;
  esac
}

# limits_json [agent…]: one JSON line an agent that has said what is left: {agent, name, at, age, minutes, left, resets,
# state, figure, say, forecast, brief, note, windows: [{minutes, name, left, resets, state, say, forecast, brief, note}]}. At the top stands the
# window with the least left, which is the one that stops the work. state: ok, out (nothing left), or again (its time
# came round since the figure was given, so what is left now is not known until the agent answers again).
# The forecast is the pace since the window began, carried on; it is only made from a figure less than half an hour old,
# with a twentieth of the window gone and a hundredth of it used, or a first burst would foretell nonsense.
limits_json() {
  local here line agent now
  here=${BASH_SOURCE[0]%/*}; now=$(agents_now)
  python3 -I "$here/workshop/limits.py" "$@" 2>/dev/null | while IFS= read -r line; do
    agent=$(jq -r .agent <<< "$line")
    jq -r --argjson now "$now" '.at as $at | .windows[] | (100 - .used | floor) as $left | (.resets - .minutes * 60) as $from
      | (if .resets > 0 and .resets <= $now then "again" elif $left <= 0 then "out" else "ok" end) as $state
      | (if $state == "ok" and .resets > 0 and ($now - $at) < 1800 and ($at - $from) >= .minutes * 3 and .used >= 1
         then ($at + (100 - .used) * ($at - $from) / .used | floor) else 0 end) as $ends
      | [.minutes, $left, .resets, $state, (if $ends == 0 then "none" elif $ends >= .resets then "lasts" else ($ends | tostring) end)] | @tsv' <<< "$line" |
    while IFS=$'\t' read -r minutes left resets state ends; do
      span=$(limits_span "$minutes"); say="" forecast="" when=""
      (( resets == 0 )) || when=$(clock_say_when "$resets")
      case "$state" in
        again) words -v say "The {limit} was reset {when}: what is left comes with its next answer" limit="$span" when="$when" ;;
        out) if [[ -n "$when" ]]; then words -v say "Nothing left of the {limit} · resets {when}" limit="$span" when="$when"; else words -v say "Nothing left of the {limit}" limit="$span"; fi ;;
        *) if [[ -n "$when" ]]; then words -v say "{percent}% of the {limit} left · resets {when}" percent="$left" limit="$span" when="$when"
           else words -v say "{percent}% of the {limit} left" percent="$left" limit="$span"; fi ;;
      esac
      case "$ends" in none) ;; lasts) words -v forecast "lasts at this pace" ;;
        *) if (( ends <= now )); then words -v forecast "runs out about now at this pace"; else words -v forecast "runs out {when} at this pace" when="$(clock_say_when "$ends")"; fi ;; esac
      # What matters most of it, for a narrow place.
      brief="" name="$(printf '%s' "${span:0:1}" | tr '[:lower:]' '[:upper:]')${span:1}"
      if [[ "$ends" != none && "$ends" != lasts ]] && (( ends > now )); then words -v brief "runs out {when}" when="$(clock_say_when "$ends")"
      elif [[ -n "$when" && "$state" != again ]]; then words -v brief "resets {when}" when="$when"; fi
      # And all of it beside the figure, which then need not be said again.
      note=$say
      if [[ "$state" == ok ]]; then note=$name; [[ -z "$when" ]] || note+=" · $(words "resets {when}" when="$when")"; fi
      if [[ "$ends" == lasts ]]; then note+=" · $forecast"; elif [[ -n "$forecast" ]]; then note+=" · ${brief:-$forecast}"; fi
      brief="$name${brief:+ · $brief}"
      N=$span S=$say F=$forecast B=$brief O=$note T=$state jq -cn --argjson m "$minutes" --argjson l "$left" --argjson r "$resets" '{minutes: $m, name: env.N, left: $l, resets: $r, state: env.T, say: env.S, forecast: env.F, brief: env.B, note: env.O}'
    done | jq -sc --argjson line "$line" --argjson now "$now" --arg name "$(agents_label "$agent")" '
      . as $w | ([$w[] | select(.state != "again")] | min_by(.left)) as $least | ($least // $w[0]) as $top
      | $top + {agent: $line.agent, name: $name, at: $line.at, age: ([$now - $line.at, 0] | max), windows: $w,
                figure: (if $top.state == "again" then "–" else "\($top.left)%" end)}'
  done
}
# limits_warn <agent>: one notice when a window of its is down to a tenth, and no other until that window has begun again.
# What was said is kept in limits/told, a line a window: agent, minutes, resets. The least left is said when two are low.
limits_warn() {
  local told="$limits_dir/told" got left note resets minutes name now said=""
  now=$(agents_now)
  while IFS=$'\t' read -r minutes resets left name note; do
    # Its resets can differ by a few seconds from one answer to the next: the same window all the same.
    if awk -F '\t' -v a="$1" -v m="$minutes" -v r="$resets" '$1 == a && $2 == m && $3 - r < 300 && r - $3 < 300 { f = 1 } END { exit !f }' "$told" 2>/dev/null; then continue; fi
    mkdir -p "$limits_dir" 2>/dev/null || return 0
    got=$(awk -F '\t' -v a="$1" -v m="$minutes" -v n="$now" '!($1 == a && $2 == m) && $3 > n' "$told" 2>/dev/null || true)
    { [[ -z "$got" ]] || printf '%s\n' "$got"; printf '%s\t%s\t%s\n' "$1" "$minutes" "$resets"; } > "$told.$$" && mv "$told.$$" "$told" || return 0
    [[ -n "$said" ]] || takumi notice pulse "$(words "{name} has {percent}% left" name="$name" percent="$left")" "$note" -1 10 >/dev/null 2>&1 || true
    said=yes
  done < <(limits_json "$1" | jq -r '.name as $n | .windows | map(select(.state != "again" and .left <= 10 and .resets > 0)) | sort_by(.left)[] | [.minutes, .resets, .left, $n, .note] | @tsv')
}
# limits_age <seconds>: how old a figure is, or nothing when it is this minute's.
limits_age() { (( $1 < 60 )) || words "{time} ago" time="$(agents_since "$1")"; }
# limits_line <agent>: its least window in one line, for its own status line.
limits_line() { limits_json "$1" | jq -r '[.say, .forecast] | map(select(. != "")) | join(" · ")'; }
