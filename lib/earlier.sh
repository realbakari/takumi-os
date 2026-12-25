#!/usr/bin/env bash
# Earlier: one timeline of your day from what Takumi already keeps. Sourced by commands/earlier/* and the Palette's
# earlier rows, never run; bash 3.2 (test/earlier-app runs it on macOS with fake restic, cliphist and niri).
# See docs/earlier.md.
#
# The sources, each read only when the window asks for a day:
#   files     the versions the hourly backups kept (restic, indexed once into $earlier_state/backups.tsv), and the
#             files changed since the last backup (their modification time)
#   copies    the clipboard history (cliphist), timed by $earlier_clip_times, which takumi clipboard keep writes
#   messages  what apps said (notices.jsonl, written by the shell)
#   apps      the window in front, once a minute ($earlier_activity, takumi earlier record), on this computer only
#   rooms     the systems updates and restore points made (/var/lib/takumi/state, names only)
#   hands     what Hands did on the computer, an act a line ($earlier_hands, lib/hands/record.py)
#   you       what you changed yourself, and what your routines did ($changes_file, lib/changes.sh)
#   agents    the Takumi commands an agent ran that changed something ($earlier_agents, lib/agents.sh)

earlier_state="$HOME/.local/state/takumi/earlier"
earlier_activity="$HOME/.local/state/takumi/activity.tsv"
earlier_clip_times="$HOME/.local/state/takumi/clipboard-times.tsv"
earlier_notices="$HOME/.local/state/takumi/notices.jsonl"
earlier_asked="$HOME/.local/state/takumi/intent/transcript.jsonl"   # what Ask ran and changed (lib/intent.sh)
earlier_hands="$HOME/.local/state/takumi/hands"   # what Hands did, a file a session (lib/hands/record.py)
earlier_agents="$HOME/.local/state/takumi/agents/ledger.tsv"   # what agents ran (lib/agents.sh)
earlier_apps_off="$HOME/.config/takumi/app-history-off"
earlier_keep_days=14          # app history older than this is let go
earlier_per_backup=300        # files listed per backup; more are counted in one row
earlier_scan_max=400          # files changed since the last backup, newest first
earlier_rooms_state=${TAKUMI_STATE:-/var/lib/takumi/state}

earlier_now() { printf '%s\n' "${TAKUMI_EARLIER_NOW:-$(date +%s)}"; }

# --- Time, on GNU date (Arch) and BSD date (the tests on a Mac) ---

earlier_fmt() { LC_ALL=C date -d "@$1" "+$2" 2>/dev/null || LC_ALL=C date -r "$1" "+$2"; }   # <epoch> <format>, in English as the shell is
earlier_ymd() { earlier_fmt "$1" %Y-%m-%d; }
# earlier_epoch <YYYY-MM-DD> [HH:MM]: that local time as an epoch.
earlier_epoch() {
  local d=$1 t=${2:-00:00}
  date -d "$d $t" +%s 2>/dev/null || date -j -f "%Y-%m-%d %H:%M:%S" "$d $t:00" +%s 2>/dev/null
}
earlier_valid_day() { [[ "$1" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ ]] && [[ -n "$(earlier_epoch "$1")" ]]; }
# The day before and after, through noon, so a change of clocks never skips or repeats one.
earlier_day_before() { earlier_ymd $(( $(earlier_epoch "$1" 12:00) - 86400 )); }
earlier_day_after() { earlier_ymd $(( $(earlier_epoch "$1" 12:00) + 86400 )); }

# earlier_when <words>: the moment words name, as an epoch; fails when they name none. A day ("today", "yesterday",
# "monday", "last friday", "3 days ago", "2026-12-05") and a time ("3pm", "3:30 pm", "15:00", "noon", "morning"),
# either or both. A time alone that is still to come today means yesterday's; a day alone means its end (the
# window then shows its last moment), today alone means now.
earlier_when() {
  local now today words w day="" time="" n target back="" h m ampm="" rest
  now=$(earlier_now); today=$(earlier_ymd "$now")
  words=$(printf '%s' "$*" | tr '[:upper:]' '[:lower:]' | sed 's/,/ /g; s/  */ /g; s/^ //; s/ $//')
  words=" $words "
  words=${words// at / }; words=${words// on / }; words=${words// this / }
  # "N days ago"
  if [[ "$words" =~ \ ([0-9]+)\ days?\ ago\  ]]; then
    n=${BASH_REMATCH[1]}; day=$today; while (( n > 0 )); do day=$(earlier_day_before "$day"); n=$((n - 1)); done
    words=${words/ ${BASH_REMATCH[1]} day ago / }; words=${words/ ${BASH_REMATCH[1]} days ago / }
  fi
  for w in $words; do
    case "$w" in
      today|tonight) day=$today ;;
      yesterday) day=$(earlier_day_before "$today") ;;
      last) back=yes ;;
      mon|monday|tue|tues|tuesday|wed|wednesday|thu|thur|thurs|thursday|fri|friday|sat|saturday|sun|sunday)
        target=$(printf '%s' "$w" | cut -c1-3)
        day=$today
        [[ "$back" == yes ]] && day=$(earlier_day_before "$day")
        n=0
        while [[ "$(earlier_fmt "$(earlier_epoch "$day" 12:00)" %a | tr '[:upper:]' '[:lower:]')" != "$target" ]] && (( n < 7 )); do
          day=$(earlier_day_before "$day"); n=$((n + 1))
        done ;;
      [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]) earlier_valid_day "$w" && day=$w ;;
      noon|midday) time=12:00 ;;
      midnight) time=00:00 ;;
      morning) time=09:00 ;;
      afternoon) time=14:00 ;;
      evening) time=19:00 ;;
      night) time=22:00 ;;
      am|pm|a.m.|p.m.) ampm=${w:0:1} ;;
      *)
        if [[ "$w" =~ ^([0-9]{1,2})([:.]([0-9]{2}))?(am|pm|a\.m\.|p\.m\.)?$ ]]; then
          h=$((10#${BASH_REMATCH[1]})); m=${BASH_REMATCH[3]:-00}; rest=${BASH_REMATCH[4]:-}
          # A bare number is an hour only beside am or pm or with minutes ("3pm", "15:00", "3 pm").
          [[ -n "$rest" || -n "${BASH_REMATCH[2]}" ]] || rest=bare
          time="$h:$m:$rest"
        else
          return 1
        fi ;;
    esac
  done
  if [[ -n "$time" && "$time" == *:*:* ]]; then
    h=${time%%:*}; rest=${time##*:}; m=${time#*:}; m=${m%%:*}
    [[ "$rest" == bare && -z "$ampm" ]] && return 1
    [[ "$rest" == bare || -z "$rest" ]] && rest=$ampm
    if [[ "$rest" == a* && $h -eq 12 ]]; then h=0; elif [[ "$rest" == p* && $h -lt 12 ]]; then h=$((h + 12)); fi
    (( h < 24 && 10#$m < 60 )) || return 1
    time=$(printf '%02d:%02d' "$h" "$((10#$m))")
  fi
  [[ -n "$day" || -n "$time" ]] || return 1
  if [[ -z "$day" ]]; then
    day=$today
    (( $(earlier_epoch "$day" "$time") <= now )) || day=$(earlier_day_before "$day")
  fi
  if [[ -z "$time" ]]; then
    if [[ "$day" == "$today" ]]; then printf '%s\n' "$now"; return 0; fi
    time=23:59
  fi
  local e; e=$(earlier_epoch "$day" "$time")
  (( e <= now )) || e=$now
  printf '%s\n' "$e"
}

# --- The apps this computer has, to name an app by its window or its message ---

earlier_app_dirs() {
  printf '%s\n' "$HOME/.local/share/applications" "$HOME/.local/share/flatpak/exports/share/applications" \
    /var/lib/flatpak/exports/share/applications /usr/share/applications
}
# Every entry once, yours first: id, name, icon, the window class it gives, tab-separated.
earlier_apps_index() {
  local d files=()
  while IFS= read -r d; do
    [[ -d "$d" ]] || continue
    for f in "$d"/*.desktop; do [[ -f "$f" ]] && files+=("$f"); done
  done < <(earlier_app_dirs)
  (( ${#files[@]} )) || return 0
  awk -F= '
    function out() { if (id != "") printf "%s\t%s\t%s\t%s\n", id, nm, ic, wm }
    FNR == 1 { out(); id = FILENAME; sub(/.*\//, "", id); sub(/\.desktop$/, "", id); nm = ic = wm = ""; sec = "" }
    /^\[/ { sec = $0; next }
    sec != "[Desktop Entry]" { next }
    $1 == "Name" && nm == "" { nm = substr($0, 6) }
    $1 == "Icon" && ic == "" { ic = substr($0, 6) }
    $1 == "StartupWMClass" && wm == "" { wm = substr($0, 16) }
    END { out() }' "${files[@]}" | awk -F'\t' '!seen[$1]++'
}
# The jq that finds an app by its id, window class, last part of its id or name.
earlier_jq_apps='
  def app_find($k): ($k | ascii_downcase) as $q
    | if $q == "" then null else
      (first($apps[] | select((.id | ascii_downcase) == $q or (.wm | ascii_downcase) == $q)) //
       first($apps[] | select((.id | ascii_downcase | split(".") | last) == $q or (.name | ascii_downcase) == $q)) // null) end;'
earlier_apps_json() {
  earlier_apps_index | jq -R -s -c 'split("\n") | map(select(. != "") | split("\t") | {id: .[0], name: (.[1] // ""), icon: (.[2] // ""), wm: (.[3] // "")})'
}

# earlier_recent_file <title>: the file of yours whose name the title starts or ends with, from what apps wrote down as used.
earlier_recent_file() {
  local xbel="$HOME/.local/share/recently-used.xbel" uri f best=""
  [[ -n "$1" && -s "$xbel" ]] || return 0
  while IFS= read -r uri; do
    uri=${uri//&amp;/&}; uri=${uri//&apos;/\'}; uri=${uri//&quot;/\"}
    [[ "$uri" == *\\* ]] && continue
    f=$(printf '%b' "${uri//%/\\x}")
    [[ "$1" == *"${f##*/}"* && ${#f} -gt 0 && "${f##*/}" == *.* && "$f" == "$HOME"/* && -f "$f" ]] || continue
    (( ${#f} > ${#best} )) && best=$f
  done < <(sed -n 's/.*<bookmark href="file:\/\/\([^"]*\)".*/\1/p' "$xbel" | tail -n 200)
  [[ -z "$best" ]] || printf '%s\n' "$best"
}

# --- The backups, indexed once ---

# earlier_restic_epoch: restic's time ("2026-12-07T14:00:03.123+01:00") as an epoch, in jq.
earlier_jq_time='
  def rtime: sub("\\.[0-9]+"; "")
    | capture("^(?<d>[0-9-]+T[0-9:]+)(?<z>Z|[+-][0-9]{2}:?[0-9]{2})?$") as $c
    | ($c.d + "Z" | fromdateiso8601)
      - (if ($c.z // "Z") == "Z" then 0
         else ($c.z | (if startswith("-") then -1 else 1 end) as $s | ltrimstr("+") | ltrimstr("-") | gsub(":"; "")
               | $s * ((.[0:2] | tonumber) * 3600 + (.[2:4] | tonumber) * 60)) end);'

# earlier_index: the files each new backup changed, from restic diff against the backup before it. The first backup
# lists nothing (all of it would be new), and a backup restic has let go takes its rows with it. Needs backup_locate.
# Prints "changed" when the index grew or shrank.
earlier_index() {
  local snaps="$earlier_state/snapshots.tsv" rows="$earlier_state/backups.tsv" done_list="$earlier_state/indexed"
  mkdir -p "$earlier_state"
  touch "$rows" "$done_list"
  local out; out=$(backup_restic snapshots --json 2>/dev/null) || return 1
  jq -r "$earlier_jq_time"' if type == "array" then . else [] end | map({t: (.time | rtime), id: .id}) | sort_by(.t) | .[] | "\(.t)\t\(.id)"' \
    <<< "$out" > "$snaps.new" || return 1
  local before after; before=$(cksum < "$rows")
  # Rows whose backups are gone go too: their versions can no longer be restored.
  awk -F'\t' 'NR == FNR { have[$2] = 1; next } ($2 in have) && ($5 in have)' "$snaps.new" "$rows" > "$rows.new"
  mv "$rows.new" "$rows"
  awk -F'\t' 'NR == FNR { have[$2] = 1; next } ($1 in have)' "$snaps.new" "$done_list" > "$done_list.new"
  mv "$done_list.new" "$done_list"
  local prev="" t id diff
  while IFS=$'\t' read -r t id; do
    [[ -n "$id" ]] || continue
    if grep -qxF "$id" "$done_list"; then prev=$id; continue; fi
    if [[ -n "$prev" ]]; then
      diff=$(backup_restic diff --json "$prev" "$id" 2>/dev/null) || { prev=$id; continue; }
      # Files only (a folder ends in /), none inside a hidden folder or hidden itself: what apps keep for themselves.
      jq -R -r --arg t "$t" --arg id "$id" --arg prev "$prev" --argjson max "$earlier_per_backup" -s '
        [split("\n")[] | fromjson? | select(type == "object" and .message_type == "change")
         | select((.path // "") | (endswith("/") or test("/\\.")) | not)
         | select(.modifier == "M" or .modifier == "+" or .modifier == "-")]
        | (.[0:$max][] | [$t, $id, .modifier, .path, (if .modifier == "-" then $prev else $id end)] | join("\t")),
          (if length > $max then [$t, $id, "more", (length - $max | tostring), $id] | join("\t") else empty end)' \
        <<< "$diff" >> "$rows"
    fi
    printf '%s\n' "$id" >> "$done_list"
    prev=$id
  done < "$snaps.new"
  mv "$snaps.new" "$snaps"
  after=$(cksum < "$rows")
  [[ "$before" == "$after" ]] || echo changed
}

# earlier_snapshot_time <id>: when that backup was made, from the index.
earlier_snapshot_time() {
  [[ -f "$earlier_state/snapshots.tsv" ]] || return 0
  awk -F'\t' -v id="$1" '$2 == id || index($2, id) == 1 { print $1; exit }' "$earlier_state/snapshots.tsv"
}
earlier_newest_backup() { [[ -f "$earlier_state/snapshots.tsv" ]] || return 0; tail -n 1 "$earlier_state/snapshots.tsv" | cut -f1; }

# earlier_beside <path> <words>: a name beside path that nothing has: "Report (14.00).odt", "Report (14.00) 2.odt".
earlier_beside() {
  local dir base stem ext cand n=2
  dir=$(dirname "$1"); base=$(basename "$1")
  if [[ "$base" == ?*.* ]]; then stem=${base%.*}; ext=".${base##*.}"; else stem=$base; ext=""; fi
  cand="$dir/$stem ($2)$ext"
  while [[ -e "$cand" || -L "$cand" ]]; do cand="$dir/$stem ($2) $n$ext"; n=$((n + 1)); done
  printf '%s\n' "$cand"
}

# --- What app history records ---

earlier_apps_on() { [[ ! -e "$earlier_apps_off" ]]; }
# One line: the window in front now, "<epoch>\t<app id>\t<title>". Nothing while the screen is locked, and no title
# for a private browser window.
earlier_sample() {
  local w app title
  pgrep -f 'shell/lock.qml' >/dev/null 2>&1 && return 0
  w=$(niri msg --json focused-window 2>/dev/null) || return 0
  app=$(jq -r 'if type == "object" then (.app_id // "") else "" end' <<< "$w" 2>/dev/null || true)
  [[ -n "$app" ]] || return 0
  title=$(jq -j '.title // ""' <<< "$w" 2>/dev/null | tr '\t\r\n' '   ' | cut -c1-200)
  [[ "$app|$title" != "org.quickshell|Drop-down" ]] || title=Terminal   # the terminal's other window (takumi window drop)
  case "$title" in *"Private Browsing"*|*"Private browsing"*|*Incognito*|*InPrivate*) title="" ;; esac
  printf '%s\t%s\t%s\n' "$(earlier_now)" "$(printf '%s' "$app" | tr '\t\r\n' '   ')" "$title"
}
earlier_prune_activity() {
  [[ -f "$earlier_activity" ]] || return 0
  awk -F'\t' -v cut=$(( $(earlier_now) - earlier_keep_days * 86400 )) '$1 >= cut' "$earlier_activity" > "$earlier_activity.new" &&
    mv "$earlier_activity.new" "$earlier_activity"
}

# --- A day ---

# earlier_day_json <YYYY-MM-DD>: the day as one JSON object: its words, the days around it, where each source
# stands, and every moment in order of time: {t, end, kind, title, detail, icon, glyph, find, actions: [{label, run}]}.
earlier_day_json() {
  local day=$1 now today start end tmp apps place="" kind="off" words="" newest
  now=$(earlier_now); today=$(earlier_ymd "$now")
  start=$(earlier_epoch "$day"); end=$(earlier_epoch "$(earlier_day_after "$day")")
  tmp=$(mktemp -d "${TMPDIR:-/tmp}/takumi-earlier.XXXXXX")
  apps=$(earlier_apps_json); [[ -n "$apps" ]] || apps='[]'
  newest=$(earlier_newest_backup); newest=${newest:-0}

  # Backups: where they stand.
  if declare -F backup_load >/dev/null; then
    backup_load
    if [[ -n "$place_kind" ]]; then
      place=$place_name; kind=on
      local when; when=$(backup_last when)
      if [[ -n "$when" ]]; then words -v words "Backed up {when} to {place}" when="$(backup_ago "$when" "$now")" place="$place_name"
      else words -v words "Not backed up to {place} yet" place="$place_name"; fi
      [[ $place_kind == disk && -z "$(backup_disk "$place_disk" 2>/dev/null || true)" ]] && { kind=away; words -v words "{place} is not plugged in · versions it kept still show" place="$place_name"; }
    fi
  fi

  # Messages.
  if [[ -s "$earlier_notices" ]]; then
    jq -c --argjson a "$start" --argjson b "$end" --argjson apps "$apps" "$earlier_jq_apps"'
      select(type == "object" and (.ts // 0) >= $a and (.ts // 0) < $b)
      | ((.app // "") | tostring) as $app | app_find($app) as $found
      | (((.summary // "") + "\n" + (.body // "")) | ltrimstr("\n") | rtrimstr("\n")) as $text
      | {t: .ts, kind: "notice", glyph: "bell",
         title: (if (.summary // "") != "" then .summary else ($app | if . == "" then "A message" else . end) end),
         detail: ([$app, ((.body // "") | split("\n")[0] | ltrimstr($app + " · ") | .[0:140])] | map(select(. != "")) | join(" · ")),
         icon: (if (.icon // "") | startswith("/") then ($found.icon // "") else ((.icon // "") | if . == "" then ($found.icon // "") else . end) end),
         actions: ([{label: "Copy again", run: ["takumi", "earlier", "copy", "--text", $text]}]
                   + (if $found != null then [{label: ("Open " + $found.name), run: ["takumi", "earlier", "app", $found.id]}] else [] end))}' \
      "$earlier_notices" 2>/dev/null >> "$tmp/m" || true
  fi

  # What you copied: the times the keeper wrote, joined with what cliphist still holds.
  local clip=off
  if command -v cliphist >/dev/null; then
    clip=on
    if [[ -s "$earlier_clip_times" ]]; then
      cliphist list 2>/dev/null > "$tmp/clip" || true
      awk -F'\t' -v a="$start" -v b="$end" '$1 >= a && $1 < b' "$earlier_clip_times" > "$tmp/times"
      jq -R -s -c --rawfile clip "$tmp/clip" '
        def picture: (capture("binary data (?<n>[0-9.]+) (?<u>[KMG]?)i?B (?<f>[a-z0-9]+) (?<w>[0-9]+)x(?<h>[0-9]+)") | "\(.w) × \(.h) · \(.n) \(.u)B") // (capture("binary data (?<s>.*) \\]\\]").s) // null;
        ($clip | split("\n") | map(select(. != "") | split("\t") | {key: .[0], value: (.[1:] | join("\t"))}) | from_entries) as $have
        | split("\n")[] | select(. != "") | split("\t") | {t: (.[0] | tonumber), id: .[1]}
        | select($have[.id] != null)
        | $have[.id] as $text | ($text | test("^\\[\\[ binary data")) as $pic
        | {t, kind: "copy", glyph: (if $pic then "picture" else "edit" end),
           title: (if $pic then "A picture" else ($text | gsub("\\s+"; " ") | .[0:120]) end),
           detail: (if $pic then (([$text | picture][0]) // "a picture") else "Copied" end),
           actions: [{label: "Copy again", run: ["takumi", "earlier", "copy", .id]}]}' "$tmp/times" >> "$tmp/m" || true
    fi
  fi

  # The apps you used: a minute at a time, folded into one moment while the same window stays in front.
  if [[ -s "$earlier_activity" ]]; then
    awk -F'\t' -v a="$start" -v b="$end" '
      $1 < a || $1 >= b { next }
      { if ($2 == app && $3 == title && $1 - last <= 180) { last = $1; next }
        if (app != "") printf "%s\t%s\t%s\t%s\n", first, last, app, title
        first = $1; last = $1; app = $2; title = $3 }
      END { if (app != "") printf "%s\t%s\t%s\t%s\n", first, last, app, title }' "$earlier_activity" |
      jq -R -c --argjson apps "$apps" "$earlier_jq_apps"'
        select(. != "") | split("\t") | {t: (.[0] | tonumber), end: ((.[1] | tonumber) + 60), app: .[2], title: (.[3] // "")}
        | .title as $caption
        | (if .app == "org.quickshell" and $caption != "" then
             first($apps[] | select((.id | startswith("takumi-")) and .name == $caption)) // app_find(.app)
           else app_find(.app) end) as $found
        | ($found.name // .app) as $name
        | ((.end - .t) / 60 | floor) as $min
        | {t, end, kind: "app", glyph: "apps", icon: ($found.icon // .app),
           title: (if .title != "" then .title else $name end),
           detail: ((if .title == "" or .title == $name then "" else $name + " · " end) + (if $min < 60 then ($min | tostring) + " min" else (($min / 60 | floor) | tostring) + " h"
                      + (if $min % 60 > 0 then " " + (($min % 60) | tostring) + " min" else "" end) end)),
           actions: [{label: ("Open " + $name), run: ["takumi", "earlier", "app", (($found.id) // .app)]}]}' >> "$tmp/m" || true
  fi

  # Files: the versions the backups kept that day.
  if [[ -s "$earlier_state/backups.tsv" ]]; then
    awk -F'\t' -v a="$start" -v b="$end" '$1 >= a && $1 < b' "$earlier_state/backups.tsv" |
      while IFS=$'\t' read -r t snap mod path from; do
        local here=no; [[ "$mod" != more && -e "$path" ]] && here=yes
        printf '%s\t%s\t%s\t%s\t%s\t%s\n' "$t" "$snap" "$mod" "$path" "$from" "$here"
      done |
      jq -R -c --arg home "$HOME" --arg place "${place:-the backups}" '
        select(. != "") | split("\t") | {t: (.[0] | tonumber), snap: .[1], mod: .[2], path: .[3], from: .[4], here: (.[5] == "yes")}
        | (.path | split("/") | last) as $name
        | (.path | split("/") | .[0:-1] | join("/") | if startswith($home) then "~" + ltrimstr($home) else . end
           | if . == "" then "/" else . end) as $dir
        | if .mod == "more" then
            {t, kind: "version", glyph: "history", title: (.path + " more files"),
             detail: "Changed before this backup; every one is in the backups",
             actions: [{label: "Open the backups", run: ["takumi", "backup", "restore"]}]}
          elif .mod == "-" then
            {t, kind: "version", glyph: "doc", title: $name, detail: ($dir + " · deleted before this backup; the one before kept it"),
             actions: [{label: "Restore it", run: ["takumi", "earlier", "restore", "--json", .from, .path]}]}
          else
            {t, kind: "version", glyph: "doc", title: $name,
             detail: ($dir + " · " + (if .mod == "+" then "new, kept by this backup" else "changed, kept by this backup" end)),
             actions: ([{label: "Restore this version", run: ["takumi", "earlier", "restore", "--json", .snap, .path]}]
                       + (if .here then [{label: "Open", run: ["takumi", "earlier", "file", .path]}] else [] end))}
          end' >> "$tmp/m" || true
  fi

  # Files changed since the last backup (all of them when there is none): their own times, newest first.
  local from=$start
  (( newest > from )) && from=$newest
  if (( from < end )); then
    earlier_scan "$from" "$end" | jq -R -c --arg home "$HOME" --arg kind "$kind" '
      select(. != "") | split("\t") | {t: (.[0] | tonumber), path: (.[1:] | join("\t"))}
      | (.path | split("/") | last) as $name
      | (.path | split("/") | .[0:-1] | join("/") | if startswith($home) then "~" + ltrimstr($home) else . end) as $dir
      | {t, kind: "file", glyph: "doc", title: $name,
         detail: ($dir + (if $kind == "off" then " · changed" else " · changed since the last backup" end)),
         actions: [{label: "Open", run: ["takumi", "earlier", "file", .path]}, {label: "Show in Files", run: ["takumi", "earlier", "file", "--show", .path]}]}' >> "$tmp/m" || true
  fi

  # Rooms: an update or a restore point made that day (their names are their times, in UTC).
  if [[ -d "$earlier_rooms_state" ]]; then
    for f in "$earlier_rooms_state"/[0-9]*-[0-9]*; do
      [[ -f "$f" ]] || continue
      printf '%s\t%s\t%s\n' "$(basename "$f")" "$(sed -n 's/^point=//p' "$f" | tail -n 1)" "$(sed -n 's/^name=//p' "$f" | tail -n 1)"
    done | jq -R -c --argjson a "$start" --argjson b "$end" --arg shell takumi '
      select(. != "") | split("\t") | select(.[0] | test("^[0-9]{8}-[0-9]{6}$"))
      | {t: (.[0] | strptime("%Y%m%d-%H%M%S") | mktime), point: (.[1] == "yes"), name: (.[2] // "")}
      | select(.t >= $a and .t < $b)
      | {t, kind: "room", glyph: (if .point then "shield" else "down" end),
         title: (if .point then "Restore point saved" else "Takumi updated" end),
         detail: (if .point then (if .name != "" then .name + " · " else "" end) + "a system to go back to"
                  else "A new system to start from; the one before stays" end),
         actions: [{label: "Show the systems", run: ["qs", "-c", $shell, "ipc", "--any-display", "call", "core", "search", "rooms"]}]}' \
      >> "$tmp/m" 2>/dev/null || true
  fi

  # What was changed that day, and by whom.
  earlier_changed "$start" "$end" >> "$tmp/m"

  touch "$tmp/m"
  local label sub
  if [[ "$day" == "$today" ]]; then label=Today
  elif [[ "$day" == "$(earlier_day_before "$today")" ]]; then label=Yesterday
  else label=$(earlier_fmt "$(earlier_epoch "$day" 12:00)" %A); fi
  sub=$(earlier_fmt "$(earlier_epoch "$day" 12:00)" "%A %d %B" | sed 's/ 0/ /')
  [[ "$label" == "$(earlier_fmt "$(earlier_epoch "$day" 12:00)" %A)" ]] && sub=$(earlier_fmt "$(earlier_epoch "$day" 12:00)" "%d %B %Y" | sed 's/^0//')
  local next="" prev
  [[ "$day" == "$today" ]] || next=$(earlier_day_after "$day")
  prev=$(earlier_day_before "$day")
  jq -s -c --arg day "$day" --arg label "$label" --arg sub "$sub" --arg prev "$prev" --arg next "$next" \
    --arg prevName "$(earlier_fmt "$(earlier_epoch "$prev" 12:00)" %A)" \
    --arg nextName "$( [[ -n "$next" ]] && { if [[ "$next" == "$today" ]]; then echo Today; else earlier_fmt "$(earlier_epoch "$next" 12:00)" %A; fi; } )" \
    --argjson start "$start" --argjson end "$end" --argjson now "$now" \
    --arg backups "$kind" --arg backupWords "$words" --arg place "$place" --arg clip "$clip" \
    --arg apps "$(earlier_apps_on && echo on || echo off)" '
    {day: $day, title: $label, subtitle: $sub, prev: $prev, next: $next, prevName: $prevName, nextName: $nextName,
     start: $start, end: $end, now: $now, today: ($next == ""),
     sources: {backups: $backups, backupWords: $backupWords, place: $place, clipboard: $clip, apps: $apps},
     moments: (sort_by(.t) | map(. + {find: ((.title + " " + .detail) | ascii_downcase)}))}' "$tmp/m"
  rm -rf "${tmp:?}"
}

# earlier_changed <from> <to>: everything changed on this computer then, whoever did it, a moment a line, each with Undo
# while it can be put back: what you did yourself (lib/changes.sh), what Ask, Hands and your agents did.
earlier_changed() {
  local start=$1 end=$2
  if declare -F changes_moments >/dev/null; then changes_moments "$start" "$end" || true; fi

  # What Ask changed: one moment a conversation that changed something, what ran in it, and Undo while any of it
  # can be put back (lib/undo.sh, takumi intent undo, docs/intent.md "Undo"). The title stays as it was once it is
  # put back, so the words under the row stay with it.
  if [[ -s "$earlier_asked" && -n "${undo_jq_asked:-}" ]]; then
    jq -cR 'fromjson? // empty' "$earlier_asked" 2>/dev/null | jq -sc "$undo_jq_asked" 2>/dev/null |
      jq -c --argjson a "$start" --argjson b "$end" '
        .[] | select(.t >= $a and .t < $b)
        | (.changes | length) as $n | (.left | length) as $left
        | (.changes | map(select(.state == "undone")) | length) as $undone
        | {t, kind: "change", glyph: "history",
           title: ("Ask changed " + ($n | tostring) + (if $n == 1 then " thing" else " things" end)),
           detail: ([(if $left == 0 and $undone > 0 then "Put back" else empty end),
                     (.changes | map(.ran | ltrimstr("takumi ")) | join(", ")),
                     (if .never == 0 then empty elif .never == $n then (if $n == 1 then "cannot be taken back" else "none can be taken back" end)
                      else (.never | tostring) + " cannot be taken back" end),
                     (if .hand == 0 then empty else "undo cannot put " + (if .hand == $n then "it" else (.hand | tostring) end) + " back"
                        + ([.changes[] | select(.state == "hand") | .stays | select(. != "")] | unique | join("; ") | if . == "" then "" else ": " + . end) end),
                     ([.left[].stays | select(. != "")] | unique | join("; ") | if . == "" then empty else "goes back in part: " + . end),
                     (.request | gsub("\\s+"; " ") | if . == "" then empty elif length > 60 then "\u201c" + .[0:59] + "…\u201d" else "\u201c" + . + "\u201d" end)]
                    | join(" · ")),
           actions: (if $left > 0 then [{label: "Undo", run: ["takumi", "intent", "undo", "--json", .id]}] else [] end)}' 2>/dev/null || true
  fi

  # What Hands did: a moment for each act on the computer, "Hands pressed Send in Mail", "Hands ran takumi theme set
  # ember", with Undo for a Takumi command that can be put back (lib/undo.sh, takumi hands undo, docs/hands.md).
  if [[ -d "$earlier_hands" ]] && ls "$earlier_hands"/*.jsonl >/dev/null 2>&1; then
    cat "$earlier_hands"/*.jsonl 2>/dev/null | jq -cnR --argjson a "$start" --argjson b "$end" '
      [inputs | fromjson? // empty | select(type == "object")] | (map(.undone // empty)) as $gone | .[]
      | select((.act | type) == "string" and ((.t // 0) | type) == "number" and .t >= $a and .t < $b)
      | {t: (.t | floor), kind: "hands", glyph: "pointer", title: .act,
         detail: (["Hands", (if (.app // "") != "" then .app else empty end),
                   (if .undo == "never" then "cannot be taken back" elif .undo == "hand" then "undo cannot put it back"
                    elif (.t | tostring) as $t | any($gone[]; . == $t) then "put back"
                    elif (.stays // "") != "" then "goes back in part: " + .stays else empty end),
                   (if (.status // 0) != 0 then "did not work" else empty end)] | join(" · ")),
         actions: (if ((.undo_argv // []) | length) > 1 and .undo_argv[0] == "takumi" and (.status // 0) == 0
                     and ((.t | tostring) as $t | any($gone[]; . == $t) | not)
                   then [{label: "Undo", run: ["takumi", "hands", "undo", (.t | tostring)]}] else [] end)}' 2>/dev/null || true
  fi

  # What an agent changed through takumi mcp serve: "Claude Code ran takumi printer remove Office", with Undo by the
  # second it ran while it can be put back (takumi agent undo, docs/undo.md). What it only read is in takumi agent ledger.
  if [[ -s "$earlier_agents" ]]; then
    awk -F '\t' -v a="$start" -v b="$end" '
      $4 == "undone" && $6 == "put back" { gone[$7] = 1 }
      $1 >= a && $1 < b && $4 == "takumi" && $7 != "" && $7 != "nothing" { line[++n] = $1 "\t" $2 "\t" $5 "\t" $7 "\t" $8; key[n] = $1 "|" $5 }
      END { for (i = 1; i <= n; i++) print line[i] "\t" ((key[i] in gone) ? "gone" : "") }' "$earlier_agents" |
      jq -Rc 'split("\t") | {t: (.[0] | tonumber), who: ({claude: "Claude Code", codex: "Codex", opencode: "OpenCode", gemini: "Gemini CLI"}[.[1]] // .[1]), ran: .[2], undo: .[3], stays: (.[4] // ""), gone: (.[5] == "gone")}
        | {t, kind: "agent", glyph: "command", title: (.who + " ran takumi " + (.ran | ltrimstr("takumi "))),
           detail: (if .gone then "Put back" elif .undo == "never" then "Cannot be taken back" + (if .stays != "" then ": " + .stays else "" end)
                    elif .undo == "hand" then "Undo cannot put it back" + (if .stays != "" then ": " + .stays else "" end)
                    elif .stays != "" then "Goes back in part: " + .stays else "Can be put back" end),
           actions: (if (.gone | not) and (.undo | startswith("takumi ")) then [{label: "Undo", run: ["takumi", "agent", "undo", (.t | tostring)]}] else [] end)}' 2>/dev/null || true
  fi
}

# earlier_scan <from> <to>: the files in your home folder last changed between two times, newest first: "<epoch>\t<path>".
# Hidden files and folders, what apps rebuild (node_modules and the like) and other disks (an open backup, a cloud
# folder) are left out.
earlier_scan() {
  local from=$1 to=$2 mins fmt
  # find counts minutes back from the clock on the wall, whatever moment the day is read for.
  mins=$(( ($(date +%s) - from) / 60 + 2 ))
  (( mins > 0 )) || mins=1
  if stat -c %Y / >/dev/null 2>&1; then fmt=(-c $'%Y\t%n'); else fmt=(-f $'%m\t%N'); fi
  find "$HOME" -xdev -maxdepth 6 \( -name '.*' -o -name node_modules -o -name __pycache__ -o -name Backups \) -prune \
    -o -type f -mmin "-$mins" -print0 2>/dev/null |
    xargs -0 stat "${fmt[@]}" 2>/dev/null |
    awk -F'\t' -v a="$from" -v b="$to" '$1 >= a && $1 < b' | sort -rn | head -n "$earlier_scan_max"
}

# earlier_window: the window's file, the checkout's own first.
earlier_window() {
  local here=$1 q
  for q in "$here/../../shell/apps/earlier.qml" /usr/share/takumi/shell/apps/earlier.qml; do
    [[ -f "$q" ]] && { (cd "$(dirname "$q")" && printf '%s/%s\n' "$(pwd -P)" "$(basename "$q")"); return 0; }
  done
  return 1
}
