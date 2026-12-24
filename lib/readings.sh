# shellcheck shell=bash
# The readings you keep in the Core at rest: three at most, each one figure. Sourced after lib/{core,clock,weather,
# calendar,bluetooth,agents,limits}.sh by commands/core/* and commands/palette/readings; runs on bash 3.2 with jq.
# A reading is a key: weather, next (what is on next), devices (the battery of what is connected over Bluetooth),
# claude, codex (what is left of an agent's limits) or city:<Area/Zone>:<City>. The ones kept are one line of
# ~/.config/takumi/shell.toml, in their order: readings = ["weather", "city:Asia/Tokyo:Tokyo"]. See docs/shell.md,
# "Readings you keep".
readings_most=3
readings_toml="$HOME/.config/takumi/shell.toml"
readings_plain="weather next devices claude codex"

readings_ok() {
  case "$1" in weather | next | devices | claude | codex) return 0 ;; esac
  [[ "$1" =~ ^city:[A-Za-z0-9_+/-]+:[^\"\\:]+$ ]]
}
# readings_kept: the ones you keep, a line each; a line of the file written by hand that names nothing is passed over.
readings_kept() {
  local k n=0
  while IFS= read -r k; do
    readings_ok "$k" || continue
    printf '%s\n' "$k"; n=$((n + 1)); (( n < readings_most )) || break
  done < <(sed -n 's/^readings[[:space:]]*=[[:space:]]*\[\(.*\)\].*/\1/p' "$readings_toml" 2>/dev/null | head -n 1 | grep -o '"[^"]*"' | tr -d '"')
}
# readings_write [key…]: only that line changes; the rest of the file is yours. With none it is written empty, as the
# shell keeps the last value it read when a line goes.
readings_write() {
  local tmp k list=""
  for k in "$@"; do list+="${list:+, }\"$k\""; done
  mkdir -p "${readings_toml%/*}" && tmp=$(mktemp "$readings_toml.XXXXXX") || return 1
  grep -v '^readings[[:space:]]*=' "$readings_toml" > "$tmp" 2>/dev/null || true
  printf 'readings = [%s]\n' "$list" >> "$tmp"
  mv "$tmp" "$readings_toml"
}
# readings_name <key>: what it is called.
readings_name() {
  case "$1" in
    weather) words "The weather" ;;
    next) words "What is on next" ;;
    devices) words "Headphones and other batteries" ;;
    claude | codex) words "What {name} has left" name="$(agents_label "$1")" ;;
    city:*) words "The time in {city}" city="${1##*:}" ;;
  esac
}
# readings_find <words>: the key they mean. 1 when they mean none; 4 for a place with several time zones, printing them.
readings_find() {
  local w found rc=0 zone city
  if readings_ok "$1"; then printf '%s\n' "$1"; return 0; fi
  w=$(printf '%s' "$1" | tr '[:upper:]' '[:lower:]' | sed -e 's/^the //' -e 's/^ *//' -e 's/ *$//')
  case "$w" in
    "") return 1 ;;
    weather | temperature | forecast) echo weather; return 0 ;;
    next | "next event" | event | events | calendar | "what is next" | "what is on next" | reminder | reminders) echo next; return 0 ;;
    devices | device | bluetooth | headphones | headphone | headset | earbuds | battery | batteries | mouse | "headphones and other batteries") echo devices; return 0 ;;
    claude | "claude code" | "claude limit" | "claude limits") echo claude; return 0 ;;
    codex | "codex limit" | "codex limits") echo codex; return 0 ;;
  esac
  w=${w#time in }; w=${w#clock in }
  found=$(clock_place "$w") || rc=$?
  (( rc != 4 )) || { clock_several "$found"; return 4; }
  (( rc == 0 )) || return 1
  IFS=$'\t' read -r zone city _ <<< "$found"
  w="city:$zone:$(clock_city_name "$city" | tr -d ':')"
  readings_ok "$w" || return 1
  printf '%s\n' "$w"
}

# readings_next: what is on next within a week, as {title, at}, from your events, the calendars you follow and your
# reminders. Merging them takes a moment, so the answer is kept until one of them changes, it has begun, or ten minutes.
readings_next() {
  local run="${XDG_RUNTIME_DIR:-$HOME/.cache}/takumi" kept now out from to f start
  kept="$run/next.json"; now=$(clock_now)
  if [[ -s "$kept" ]] && jq -e --argjson now "$now" '($now - .made) < 600 and $now >= .made and (.at == 0 or .at > $now)' "$kept" >/dev/null 2>&1; then
    for f in "$calendar_events" "$calendar_subs" "$remind_file" "$calendar_cache"; do [[ ! -e "$f" || "$kept" -nt "$f" ]] || { f=changed; break; }; done   # one of the same moment counts as newer
    if [[ "$f" != changed ]]; then jq -c 'select(.at > 0)' "$kept"; return 0; fi
  fi
  from=$(clock_date "$now" +%Y-%m-%d); to=$(clock_date $(( now + 604800 )) +%Y-%m-%d)
  out=$(takumi calendar list --from "$from" --to "$to" 2>/dev/null | jq -c --arg now "$(clock_date "$now" +%Y-%m-%dT%H:%M)" '
    [.items[]? | select((.allday | not) and .source != "timer" and .source != "birthday" and (.start // "") > $now)] | sort_by(.start) | .[0] // empty | {title, start}' 2>/dev/null) || out=""
  start=0; [[ -z "$out" ]] || start=$(clock_epoch "$(jq -r '.start | sub("T"; " ") | .[0:16]' <<< "$out")") || start=0
  mkdir -p "$run" 2>/dev/null || true
  [[ -n "$out" ]] || out="{}"
  out=$(jq -c --argjson now "$now" --argjson at "${start:-0}" '{title: (.title // ""), at: $at, made: $now}' <<< "$out")
  { (umask 077; printf '%s\n' "$out" > "$kept.$$") && mv "$kept.$$" "$kept"; } 2>/dev/null || true
  jq -c 'select(.at > 0)' <<< "$out"
}

# readings_json <key>: the reading as it is now, or nothing while there is none (no headphones, nothing on this week, an
# agent that has not said). {key, name, open: the panel that has the rest, say: the whole of it in a sentence, age} and
# one of: figure; at (a moment: its time, or its day when that is not today); offset (a clock, in seconds east of UTC).
# icon stands before the figure, or tag, a word, where two of a kind would look alike. quiet: said in place of `say`
# while the screen is shared; hint: the same beside its figure, which it need not repeat.
readings_json() {
  local key=$1 got now off city list n v name lowest=101 say="" icon=bt a
  now=$(clock_now)
  case "$key" in
    weather)
      weather_shown || return 0
      weather_cached >/dev/null || weather_again
      weather_cached "" "$weather_stale" | jq -c --argjson now "$now" '
        (.code // -1) as $c | (.day != false) as $day
        | {icon: (if ([95, 96, 99] | index($c)) then "storm" elif ([71, 73, 75, 77, 85, 86] | index($c)) then "snow" elif $c >= 51 then "rain"
                  elif $c == 45 or $c == 48 then "fog" elif $c == 3 then "cloud" elif $c == 2 and $day then "cloudsun" elif $day then "sun" else "moon" end),
           figure: "\(.temp | tostring | sub("^-"; "−"))°", say: .line, age: ($now - .fetched), open: "today"}' ;;
    city:*)
      got=${key#city:}; city=${got#*:}; got=${got%%:*}
      [[ -f "$TAKUMI_ZONEINFO/$got" ]] || return 0
      off=$(clock_offset "$got")
      T="$city · $(words_weekday "$(( now + off - $(clock_offset) ))") · $(clock_diff $(( off - $(clock_offset) )))" C=$city jq -cn --argjson o "$off" \
        '{tag: env.C, offset: $o, say: env.T, age: 0, open: "today"}' ;;
    next)
      got=$(readings_next); [[ -n "$got" ]] || return 0
      a=$(jq -r .at <<< "$got"); say=$(clock_say_when "$a")
      W=$say Q="$(words "What is on next") · $say" jq -c '{icon: "calendar", at: .at, say: "\(.title) · \(env.W)", quiet: env.Q, age: 0, open: "today"}' <<< "$got" ;;
    devices)
      command -v bluetoothctl >/dev/null || return 0
      while IFS=$'\t' read -r a name; do
        v=$(bt_battery "$a"); [[ -n "$v" ]] || continue
        bt_named "$a" "$name" || name=$(words "Bluetooth device")
        words -v n "{name} {percent}%" name="$name" percent="$v"; say+="${say:+ · }$n"
        if (( v < lowest )); then lowest=$v; icon=bt; [[ "$(bt_kind "$a")" != headphones ]] || icon=headphones; fi
      done < <(bt_devices Connected 2>/dev/null)
      (( lowest <= 100 )) || return 0
      S=$say I=$icon jq -cn --argjson v "$lowest" '{icon: env.I, figure: "\($v)%", low: ($v <= 15), say: env.S, age: 0, open: "quick"}' ;;
    claude | codex)
      limits_json "$key" | jq -c '{tag: (.name | split(" ")[0]), figure: .figure, say: ([.name, .say, .forecast] | map(select(. != "")) | join(" · ")), hint: "\(.name) · \(.note)", age: .age, open: "workshop"}' ;;
  esac | K=$key N=$(readings_name "$key") jq -c '{key: env.K, name: env.N} + .'
}
