#!/usr/bin/env bash
# Computer Health: one picture of the machine from what Takumi already knows. Sourced by commands/health/* and the
# Palette's health rows; runs on bash 3.2 (the tests use fake /sys, /proc, df, ps-free process tables, smartctl answers,
# restic and ufw on macOS). Needs jq. See docs/health.md.
#
# Every area is one JSON object, so the window (shell/apps/health.qml), the words at a terminal and the report read
# the same thing:
#   {id, title, glyph, status, word, line, figures: [{label, value, unit}], verbs: [{text, glyph, run, talk}], ...}
#   status   ok, waits (something waits on you: amber), failed (something failed: red) or none (nothing here to say)
#   word     a few words for the list of areas ("91%", "38 GB free", "2 h ago")
#   line     the one sentence the area opens with
#   verbs    what can be done: run is a takumi line; talk is true when it is a conversation (lib/core.sh)
# It is said in the person's language (lib/words.sh), but for an area's title, a figure's label and a verb's text:
# the window and the report find things by those, so they stay English here and are said in the language where they
# are shown (Words.tr in the window, health_words at a terminal).
# Nothing here asks for a password or writes outside the home folder and $XDG_RUNTIME_DIR.
declare -F words >/dev/null || . "$(dirname "${BASH_SOURCE[0]}")/words.sh"

health_sys=${TAKUMI_SYSFS:-/sys}
health_proc=${TAKUMI_PROCFS:-/proc}
health_hwmon=${TAKUMI_HWMON:-$health_sys/class/hwmon}
health_state="$HOME/.local/state/takumi"
health_run="${XDG_RUNTIME_DIR:-$HOME/.local/state/takumi}/takumi-health"
health_drives_file="$health_state/health/drives.json"
health_pacman_log=${TAKUMI_PACMAN_LOG:-/var/log/pacman.log}
health_pacman_cache=${TAKUMI_PACMAN_CACHE:-/var/cache/pacman/pkg}
health_areas="battery storage updates backups security heat load drives"

health_now() { printf '%s' "${TAKUMI_NOW:-$(date +%s)}"; }
health_date() { date -d "@$1" "+$2" 2>/dev/null || date -r "$1" "+$2"; }   # <epoch> <format>

# health_ago <epoch>: "just now", "12 min ago", "3 h ago", "yesterday", "4 days ago", "on 3 Nov 2025".
health_ago() {
  local s now; now=$(health_now); s=$(( now - $1 ))
  if (( s < 90 )); then words "just now"
  elif (( s < 3600 )); then words "{n} min ago" n=$(( (s + 30) / 60 ))
  elif (( s < 86400 )); then words "{n} h ago" n=$(( (s + 1800) / 3600 ))
  elif (( s < 172800 )); then words "yesterday"
  elif (( s < 60 * 86400 )); then words_n $(( s / 86400 )) "{n} day ago" "{n} days ago"
  else words "on {date}" date="$(words_day "$1" year)"; fi
}

# health_size <bytes>: "41 GB", "1.5 TB", "820 MB", "12 KB", as the disk's maker counts (1000s).
health_size() {
  words_size "$(LC_ALL=C awk -v b="${1:-0}" 'BEGIN {
    if (b >= 1e12) printf (b < 1e13 ? "%.1f TB" : "%.0f TB"), b / 1e12
    else if (b >= 1e9) printf (b < 1e10 ? "%.1f GB" : "%.0f GB"), b / 1e9
    else if (b >= 1e6) printf "%.0f MB", b / 1e6
    else printf "%.0f KB", (b < 1000 ? 1 : b / 1000) }')"
}
# health_figsize <label> <bytes>: a figure of a size, its value and unit apart ("41", "GB"), so the unit is drawn dimmer.
health_figsize() { local s; s=$(health_size "$2"); health_fig "$1" "${s%%"$words_join"*}" "${s#*"$words_join"}"; }

# health_figsaid <label> <number> <words>: a figure whose unit is a sentence round the number ("3 days ago", "vor 3
# Tagen"): what comes before the number stays with it, what follows is the unit.
health_figsaid() { health_fig "$1" "${3%%"$2"*}$2" "$(sed 's/^ *//' <<< "${3#*"$2"}")"; }

# health_fig <label> <value> [unit]: one figure, as JSON.
health_fig() { jq -cn --arg l "$1" --arg v "$2" --arg u "${3:-}" '{label: $l, value: $v, unit: $u}'; }
# health_verb <text> <glyph> <talk true|false> <argv...>: one verb, as JSON.
health_verb() {
  local t=$1 g=$2 k=$3; shift 3
  jq -cn --arg t "$t" --arg g "$g" --argjson k "$k" '{text: $t, glyph: $g, talk: $k, run: $ARGS.positional}' --args "$@"
}
# health_list <json lines>: a JSON array of them.
health_list() { if [[ -z "$1" ]]; then echo '[]'; else jq -cs . <<< "$1"; fi; }
# For the areas jq puts together: say("name"; {n: 3}) is the sentence given to it as --arg name, filled in.
# shellcheck disable=SC2016 # jq's own program
health_say='def say($k; $with): reduce ($with | to_entries[]) as $p ($ARGS.named[$k]; split("{" + $p.key + "}") | join($p.value | tostring));'

# --- Battery ------------------------------------------------------------------------------------------------------

# The batteries now (lib/power.sh, power_cell_json and power_battery), the cycles, the charge limit, and what they held
# full once a day for two years (~/.local/state/takumi/battery-health.tsv, written by takumi power battery), drawn as a
# line of health over months. Under 70% of what it held new waits on you, as takumi doctor says.
health_battery() {
  local cell now pct=-1 status="" figs="" verbs="" st word line trend
  cell=$(power_cell_json 2>/dev/null || echo null)
  if [[ "$cell" == null || -z "$cell" ]]; then
    jq -cn --arg w "$(words "No battery")" --arg l "$(words "This computer runs from the wall: it has no battery to look after")" \
      '{id: "battery", title: "Battery", glyph: "battery", status: "none", word: $w, line: $l, figures: [], verbs: [], trend: []}'
    return 0
  fi
  now=$(power_battery 2>/dev/null || true)
  if [[ -n "$now" ]]; then read -r pct status _ <<< "$now"; fi
  trend=$(health_battery_trend)
  local health wh design cycles limit kept note=""
  health=$(jq -r .health <<< "$cell"); wh=$(jq -r .wh <<< "$cell"); design=$(jq -r .design <<< "$cell")
  cycles=$(jq -r .cycles <<< "$cell"); limit=$(jq -r .limit <<< "$cell")
  st=ok
  if (( health < 0 )); then word="${pct}%"; words -v line "The battery does not say how much it holds compared with new"
  else
    words -v word "{percent}% health" percent="$health"
    if (( health < 70 )); then st=waits
      words -v line "The battery holds {percent}% of what it did when new: it lasts less, and can be replaced" percent="$health"
    else words -v line "The battery holds {percent}% of what it did when new" percent="$health"; fi
  fi
  [[ "$pct" =~ ^[0-9]+$ ]] && figs+="$(health_fig "Charge now" "$pct" "%")"$'\n'
  (( health >= 0 )) && figs+="$(health_fig "Health" "$health" "%")"$'\n'
  [[ "$wh" != -1 ]] && figs+="$(health_fig "Holds when full" "$(words_figure "$wh")" "$(words "of {n} Wh" n="$(words_figure "$design")")")"$'\n'
  (( cycles > 0 )) && figs+="$(health_fig "Charge cycles" "$cycles" "")"$'\n'
  # Lifted to charge to full once, the limit comes back when the charger goes: the verb puts it back now.
  if [[ "$(jq -r .once <<< "$cell")" == true ]]; then
    kept=$(jq -r .kept <<< "$cell")
    verbs+="$(health_verb "$(words "Keep it at {percent}% now" percent="$kept")" leaf true takumi power charge-limit "$kept")"$'\n'
  elif (( limit == 100 )); then verbs+="$(health_verb "Stop charging at 80%" leaf true takumi power charge-limit 80)"$'\n'
  elif (( limit > 0 )); then figs+="$(health_fig "Charging stops at" "$limit" "%")"$'\n'
    verbs+="$(health_verb "Charge to full once" bolt true takumi power charge-limit once)"$'\n'; fi
  words -v note "Takumi notes what the battery holds once a day; the line fills in over the coming weeks"
  jq -cn --arg st "$st" --arg w "$word" --arg l "$line" --argjson f "$(health_list "$figs")" --argjson v "$(health_list "$verbs")" \
    --argjson t "$trend" --argjson c "$cell" --arg s "${status:-unknown}" --arg note "$note" \
    '{id: "battery", title: "Battery", glyph: "battery", status: $st, word: $w, line: $l, figures: $f, verbs: $v,
      trend: $t, cell: $c, charging: ($s == "charging" or $s == "full"),
      trendNote: (if ($t | length) >= 2 then "" else $note end)}'
}

# The capacity samples as [[epoch, health %, Wh]], oldest first, at most one a week once there are many, so two
# years is about a hundred points.
health_battery_trend() {
  local f="$health_state/battery-health.tsv"
  [[ -r "$f" ]] || { echo '[]'; return 0; }
  awk -F '\t' 'BEGIN { n = 0 } $1 ~ /^[0-9]+$/ && $4 ~ /^[0-9]+$/ { e[n] = $1; h[n] = $4; w[n] = ($2 ~ /^[0-9.]+$/ ? $2 : -1); n++ }
    END {
      step = (n > 120) ? int(n / 104) : 1; out = ""
      for (i = 0; i < n; i++) if (i % step == 0 || i == n - 1)
        out = out (out == "" ? "" : ",") "[" e[i] "," h[i] "," w[i] "]"
      print "[" out "]"
    }' "$f"
}

# --- Storage ------------------------------------------------------------------------------------------------------

# The disk Takumi runs from: what is free of its size. Under 8 GB, updates cannot be prepared (takumi update
# check-space); takumi doctor fix removes old downloads. Both wait on you.
health_storage() {
  local line size used free st=ok word sent figs="" verbs=""
  line=$(df -Pk / 2>/dev/null | awk 'NR == 2 { print $2, $3, $4 }') || line=""
  if [[ -z "$line" ]]; then
    jq -cn --arg w "$(words "Unknown")" --arg l "$(words "The disk did not say how full it is")" \
      '{id: "storage", title: "Storage", glyph: "drive", status: "none", word: $w, line: $l, figures: [], verbs: []}'
    return 0
  fi
  read -r size used free <<< "$line"
  size=$(( size * 1024 )); used=$(( used * 1024 )); free=$(( free * 1024 ))
  local pct=0 left; (( size > 0 )) && pct=$(( used * 100 / size ))
  left=$(health_size "$free")
  words -v word "{size} free" size="$left"
  if (( free < 5000000000 )); then st=waits; words -v sent "Only {size} free: apps can stop saving, and updates cannot be prepared" size="$left"
  elif (( free < 8000000000 )); then st=waits; words -v sent "{size} free: updates need 8 GB to prepare the next system" size="$left"
  else words -v sent "{size} free of {whole}" size="$left" whole="$(health_size "$size")"; fi
  figs+="$(health_figsize Free "$free")"$'\n'
  figs+="$(health_figsize "In use" "$used")"$'\n'
  figs+="$(health_figsize "Whole disk" "$size")"$'\n'
  verbs+="$(health_verb "Free up space" drive true takumi update clean)"$'\n'
  if command -v baobab >/dev/null 2>&1; then verbs+="$(health_verb "See what fills it" folder false baobab)"$'\n'; fi
  jq -cn --arg st "$st" --arg w "$word" --arg l "$sent" --argjson f "$(health_list "$figs")" --argjson v "$(health_list "$verbs")" \
    --argjson p "$pct" --argjson free "$free" --argjson size "$size" \
    '{id: "storage", title: "Storage", glyph: "drive", status: $st, word: $w, line: $l, figures: $f, verbs: $v, usedPercent: $p, free: $free, size: $size}'
}

# What is big, for takumi health space (slow: du reads every file). The home's own folders, the Trash, apps' caches,
# Flatpak apps and the packages updates downloaded; the six biggest, as [{what, bytes, size, path}].
health_space() {
  local d out="" b
  add() { [[ -d "$2" ]] || return 0; b=$(du -skx "$2" 2>/dev/null | awk '{ print $1 * 1024 }'); [[ -n "$b" && "$b" -gt 0 ]] || return 0
    out+="$(jq -cn --arg w "$1" --arg p "$2" --argjson b "$b" --arg s "$(health_size "$b")" '{what: $w, path: $p, bytes: $b, size: $s}')"$'\n'; }
  for d in "$HOME"/*/; do
    d=${d%/}; [[ -d "$d" && ! -L "$d" ]] || continue
    add "${d##*/}" "$d"
  done
  add "$(words "The Trash")" "$HOME/.local/share/Trash"
  add "$(words "Apps' caches")" "$HOME/.cache"
  add "$(words "Flatpak apps")" "$HOME/.local/share/flatpak"
  add "$(words "Downloaded updates")" "$health_pacman_cache"
  health_list "$out" | jq -c 'sort_by(-.bytes) | .[:6]'
}

# --- Updates ------------------------------------------------------------------------------------------------------

# How many wait and whether a new system is ready (~/.local/state/takumi/updates.json, takumi update check), when the
# last update ran (rooms_updated), the room in use and the one "Go back" would start (lib/rooms.sh).
health_updates() {
  local f="$health_state/updates.json" count="" checked="" ready=false important="" last="" days=-1 st=ok word line
  local figs="" verbs="" cur="" prev="" curl="" prevl="" rooms=false
  if [[ -s "$f" ]]; then
    count=$(jq -r '.count // empty' "$f" 2>/dev/null || true); checked=$(jq -r '.checked // empty' "$f" 2>/dev/null || true)
    # The ones people know by name, each in the language ("graphics drivers"), as one list.
    local one
    while IFS= read -r one; do
      [[ -n "$one" ]] || continue
      words_as_is one "$one"
      if [[ -z "$important" ]]; then important=$one; else words -v important "{list}, {next}" list="$important" next="$one"; fi
    done < <(jq -r '(.important // []) | if type == "array" then .[] else tostring end' "$f" 2>/dev/null || true)
  fi
  if declare -F updates_ready >/dev/null && updates_ready >/dev/null 2>&1; then ready=true; fi
  if declare -F rooms_updated >/dev/null; then
    last=$(rooms_updated "$health_pacman_log")
    [[ -z "$last" ]] || days=$(rooms_days "$last" "$(health_now)")
    (( days >= 0 )) || [[ -z "$last" ]] || days=0
  fi
  if declare -F rooms_current >/dev/null; then
    cur=$(rooms_current 2>/dev/null || true)
    if [[ -n "$cur" ]]; then
      rooms=true; curl=$(rooms_when "$cur" 2>/dev/null || echo "$cur")
      prev=$(health_previous_room "$cur"); [[ -n "$prev" ]] && prevl=$(rooms_when "$prev" 2>/dev/null || echo "$prev")
    fi
  fi
  local lastw="" failure="" counted=""
  if [[ -s "$f" ]]; then
    failure=$(updates_get checkError)
    counted=$(updates_get room)
    if [[ -n "$counted" && "$counted" != "$cur" ]]; then count=""; checked=""; failure=""; fi
  fi
  if (( days == 0 )); then words -v lastw "today"; elif (( days == 1 )); then words -v lastw "yesterday"
  elif (( days > 1 )); then words_n -v lastw "$days" "{n} day ago" "{n} days ago"; fi
  if [[ $ready == true ]]; then st=waits; words -v word "Ready to restart"; words -v line "A new system is ready: it starts the next time you restart"
    verbs+="$(health_verb "Restart now" restart true takumi power restart)"$'\n'
  elif (( days > 30 )); then st=waits; words_n -v word "$days" "{n} day old" "{n} days old"
    words_n -v line "$days" "Last updated {n} day ago: updating brings fixes and keeps it safe" "Last updated {n} days ago: updating brings fixes and keeps it safe"
    verbs+="$(health_verb "Update" down true takumi update)"$'\n'
  elif [[ -n "$failure" ]]; then
    st=waits; words -v word "Check failed"; words -v line "The last update check failed. Try again."
  elif [[ "$count" =~ ^[1-9][0-9]{0,9}$ ]]; then
    words_n -v word "$count" "{n} waiting" "{n} waiting"
    if [[ -n "$important" ]]; then
      words_n -v line "$count" "{n} waiting, {names}; your system is not touched until you restart" "{n} waiting, {names} among them; your system is not touched until you restart" names="$important"
    else words_n -v line "$count" "{n} waiting; your system is not touched until you restart" "{n} waiting; your system is not touched until you restart"; fi
    verbs+="$(health_verb "Update" down true takumi update)"$'\n'
  elif [[ "$count" == 0 ]] && updates_fresh "$checked" "$failure" "$(health_now)"; then
    words -v word "No updates waiting"
    words -v line "Nothing is waiting to be updated"
  else
    if [[ "$checked" =~ ^[1-9][0-9]{0,10}$ ]]; then words -v word "Check again"; else words -v word "Not checked yet"; fi
    words -v line "Look for updates to see what is available."
  fi
  if [[ "$count" =~ ^[1-9][0-9]{0,9}$ ]] || { [[ "$count" == 0 ]] && updates_fresh "$checked" "$failure" "$(health_now)"; }; then
    figs+="$(health_fig Waiting "$count" "")"$'\n'
  fi
  if (( days > 1 )); then figs+="$(health_figsaid "Last updated" "$days" "$lastw")"$'\n'; elif [[ -n "$lastw" ]]; then figs+="$(health_fig "Last updated" "$lastw" "")"$'\n'; fi
  [[ "$checked" =~ ^[1-9][0-9]{0,10}$ ]] && (( checked <= $(health_now) )) && figs+="$(health_fig "Last looked" "$(health_ago "$checked")" "")"$'\n'
  verbs+="$(health_verb "Look for updates" search true takumi update check)"$'\n'
  if [[ -n "$prev" ]]; then verbs+="$(health_verb "Go back" history true takumi rollback)"$'\n'; fi
  local here back=""
  if [[ $rooms == true ]]; then words -v here "You are on the system from {date}" date="$curl"
  else words -v here "Updates happen in place on this computer: there is no earlier system to go back to"; fi
  [[ -z "$prevl" ]] || words -v back "Going back starts the system from {date} at the next restart. Your files stay as they are, and the system you use now is kept, so you can come back to it." date="$prevl"
  jq -cn --arg st "$st" --arg w "$word" --arg l "$line" --argjson f "$(health_list "$figs")" --argjson v "$(health_list "$verbs")" \
    --argjson rooms "$rooms" --arg cur "$curl" --arg prev "$prevl" --arg here "$here" --arg back "$back" \
    '{id: "updates", title: "Updates", glyph: "restart", status: $st, word: $w, line: $l, figures: $f, verbs: $v,
      rooms: $rooms, room: $cur, previous: $prev, roomLine: $here, goBack: $back}'
}

# The room "Go back" starts (lib/rooms.sh, rooms_previous), read from the rooms' state in /var/lib/takumi/state, which
# anyone may read, when the rooms themselves are out of reach (their top is root's).
health_previous_room() {
  local cur=$1 p n st
  p=$(rooms_previous 2>/dev/null || true)
  if [[ -n "$p" ]]; then echo "$p"; return 0; fi
  for n in $(ls -1 "$TAKUMI_STATE" 2>/dev/null | sort -r); do
    [[ "$n" =~ ^[0-9]{8}-[0-9]{6}$ && "$n" != "$cur" ]] || continue
    st=$(state_get "$n" status)
    [[ "$st" == good || "$st" == left ]] || continue
    if [[ "$(state_get "$n" point)" == yes ]]; then [[ "$(state_get "$n" parent)" == "$cur" ]] && { echo "$n"; return 0; }
    elif [[ "$n" < "$cur" ]]; then echo "$n"; return 0; fi
  done
  return 0
}

# --- Backups ------------------------------------------------------------------------------------------------------

# takumi backup status --json (lib/backup.sh): off waits on you, a backup that went wrong failed, one older than a
# week or a disk that has not been plugged in waits.
health_backups() {
  local j st=ok word line verbs="" figs="" when=""
  j=$(takumi backup status --json 2>/dev/null) || j=""
  jq -e 'type == "object"' >/dev/null 2>&1 <<< "${j:-0}" || j='{"setup":false}'
  if [[ "$(jq -r .setup <<< "$j")" != true ]]; then
    jq -cn --argjson v "[$(health_verb "Set up backups" drive true takumi backup setup)]" --arg w "$(words "Off")" \
      --arg l "$(words "Backups are off: a lost or broken computer would take your files with it")" \
      --arg d "$(words "Every hour, to a USB disk or a cloud, encrypted with a key only you have")" \
      '{id: "backups", title: "Backups", glyph: "history", status: "waits", word: $w, line: $l, figures: [], verbs: $v, detail: $d}'
    return 0
  fi
  local state problem present place age=-1
  state=$(jq -r .state <<< "$j"); problem=$(jq -r '.problem // ""' <<< "$j"); present=$(jq -r '.present' <<< "$j"); place=$(jq -r '.place // ""' <<< "$j")
  when=$(jq -r '.when // empty' <<< "$j")
  [[ "$when" =~ ^[0-9]+$ ]] && age=$(( $(health_now) - when ))
  line=$(jq -r .line <<< "$j")
  if [[ $state == running ]]; then words -v word "Backing up"
  elif [[ -n "$problem" ]]; then st=failed; words -v word "Did not finish"; words -v line "The last backup did not finish: {why}" why="$problem"
  elif [[ $state == never ]]; then st=waits; words -v word "Not yet"; words -v line "Not backed up yet"
  else
    word=$(health_ago "$when")
    if (( age > 7 * 86400 )); then st=waits; words -v line "The last backup was {when}" when="$word"; fi
  fi
  if [[ $present == false && $st == ok ]]; then st=waits; fi
  [[ -n "$place" ]] && figs+="$(health_fig Where "$place" "")"$'\n'
  [[ -n "$when" ]] && figs+="$(health_fig "Last backup" "$(health_ago "$when")" "")"$'\n'
  local bytes; bytes=$(jq -r '.bytes // empty' <<< "$j")
  [[ "$bytes" =~ ^[0-9]+$ ]] && figs+="$(health_figsize Size "$bytes")"$'\n'
  [[ $state == running ]] || verbs+="$(health_verb "Back up now" history true takumi backup now)"$'\n'
  verbs+="$(health_verb "Get files back" folder true takumi backup restore)"$'\n'
  jq -cn --arg st "$st" --arg w "$word" --arg l "$line" --argjson f "$(health_list "$figs")" --argjson v "$(health_list "$verbs")" \
    --arg d "$(jq -r '.detail // ""' <<< "$j")" \
    '{id: "backups", title: "Backups", glyph: "history", status: $st, word: $w, line: $l, figures: $f, verbs: $v, detail: $d}'
}

# --- Security -----------------------------------------------------------------------------------------------------

# Four checks anyone can read: the firewall (lib/firewall.sh), whether the disk is encrypted (the root's device is a
# LUKS mapping), Secure Boot (the firmware's own variables, lib/security.sh) and whether the screen locks by itself
# (lib/power.sh). A firewall that is off or a screen that never locks waits on you; an unencrypted disk or Secure
# Boot off is said, with what can be done, but does not: neither is a fault, and the disk is chosen at install.
health_security() {
  local checks="" waits=0 fw enc sb lb lp fwn encn sbn lockn first=""   # first: the first thing that waits, as a sentence
  words -v fwn "Firewall"; words -v encn "Disk encryption"; words -v sbn "Secure Boot"; words -v lockn "Screen lock"
  fw=$(firewall_state 2>/dev/null || echo none)
  case "$fw" in
    on) checks+="$(health_check "$fwn" on "$(words "On: other devices cannot connect unless you allow an app")" "")"$'\n' ;;
    restart) waits=$((waits + 1)); words -v first "The firewall is on now, but off after a restart"
      checks+="$(health_check "$fwn" waits "$(words "On now, but off after a restart")" "$(health_verb "Keep it on" shield true takumi firewall on)")"$'\n' ;;
    off) waits=$((waits + 1)); words -v first "The firewall is off: other devices can reach anything this computer offers"
      checks+="$(health_check "$fwn" waits "$(words "Off: other devices can reach anything this computer offers")" "$(health_verb "Turn on" shield true takumi firewall on)")"$'\n' ;;
    *) checks+="$(health_check "$fwn" none "$(words "Not installed")" "")"$'\n' ;;
  esac
  enc=$(health_encrypted)
  case "$enc" in
    yes) checks+="$(health_check "$encn" on "$(words "On: without your password the disk cannot be read")" "")"$'\n' ;;
    no) checks+="$(health_check "$encn" off "$(words "Off: anyone holding the disk can read your files. Encryption is chosen when Takumi is installed")" "")"$'\n' ;;
    *) checks+="$(health_check "$encn" none "$(words "Unknown")" "")"$'\n' ;;
  esac
  sb=$(security_boot_state 2>/dev/null || echo none)
  case "$sb" in
    on) checks+="$(health_check "$sbn" on "$(words "On: the computer starts only what its keys signed")" "")"$'\n' ;;
    off) checks+="$(health_check "$sbn" off "$(words "Off: the computer starts whatever is on the disk")" "$(health_verb "Set up Secure Boot" shield true takumi security secure-boot)")"$'\n' ;;
    setup) checks+="$(health_check "$sbn" off "$(words "Ready for this computer's own keys")" "$(health_verb "Finish setting up" shield true takumi security secure-boot)")"$'\n' ;;
    *) checks+="$(health_check "$sbn" none "$(words "This computer's firmware has none")" "")"$'\n' ;;
  esac
  lb=$(power_lock_after battery 2>/dev/null || echo 10); lp=$(power_lock_after power 2>/dev/null || echo 20)
  if [[ "$lb" == 0 || "$lp" == 0 ]]; then
    waits=$((waits + 1))
    local w fixv never
    if [[ "$lb" == 0 && "$lp" == 0 ]]; then
      words -v w "Never: anyone passing can use it while you are away"; words -v never "The screen never locks: anyone passing can use it while you are away"
    elif [[ "$lb" == 0 ]]; then words -v w "Never on battery"; words -v never "The screen never locks on battery"
    else words -v w "Never when plugged in"; words -v never "The screen never locks when plugged in"; fi
    if [[ "$lb" == 0 ]]; then fixv=$(health_verb "Lock after 10 minutes" lock true takumi power when lock 10 battery)
    else fixv=$(health_verb "Lock after 20 minutes" lock true takumi power when lock 20 power); fi
    [[ -n "$first" ]] || first=$never
    checks+="$(health_check "$lockn" waits "$w" "$fixv")"$'\n'
  else
    checks+="$(health_check "$lockn" on "$(words "After {battery} min on battery, {power} min plugged in" battery="$lb" power="$lp")" "")"$'\n'
  fi
  local st=ok word line="" good=() i last
  words -v word "All set"
  [[ "$fw" == on ]] && good+=("$(words "the firewall is on")")
  [[ "$enc" == yes ]] && good+=("$(words "the disk is encrypted")")
  [[ "$sb" == on ]] && good+=("$(words "Secure Boot is on")")
  words -v last "the screen locks by itself"
  # One sentence of them, joined as the language joins clauses ("a, b and c").
  for (( i = 0; i < ${#good[@]}; i++ )); do
    if [[ -z "$line" ]]; then line=${good[i]}; else words -v line "{said}, {next}" said="$line" next="${good[i]}"; fi
  done
  if [[ -z "$line" ]]; then line=$last; else words -v line "{said} and {last}" said="$line" last="$last"; fi
  line="$(tr '[:lower:]' '[:upper:]' <<< "${line:0:1}")${line:1}"
  if (( waits )); then st=waits; line=$first; words_n -v word "$waits" "{n} to look at" "{n} to look at"; fi
  jq -cn --arg st "$st" --arg w "$word" --arg l "$line" --argjson c "$(health_list "$checks")" \
    '{id: "security", title: "Security", glyph: "shield", status: $st, word: $w, line: $l, figures: [],
      verbs: [$c[] | .verb | select(. != null)], checks: $c}'
}
health_check() { jq -cn --arg w "$1" --arg s "$2" --arg t "$3" --arg v "$4" '{what: $w, state: $s, words: $t, verb: (if $v == "" then null else ($v | fromjson) end)}'; }
# yes, no, or unknown: whether / sits on an encrypted (LUKS) mapping, as lsblk sees it, through any LVM between.
health_encrypted() {
  local src
  src=$(findmnt -no SOURCE / 2>/dev/null | sed 's/\[.*//') || src=""
  [[ -n "$src" ]] || { echo unknown; return 0; }
  local types
  types=$(lsblk -sno TYPE "$src" 2>/dev/null) || { echo unknown; return 0; }
  if grep -qx crypt <<< "$types"; then echo yes; else echo no; fi
}

# --- Temperatures and fans ----------------------------------------------------------------------------------------

# /sys/class/hwmon: each chip's hottest sensor, named for what it is, and each fan. Hot is within 5 °C of the limit the
# chip gives (crit, else max), or 95 °C without one: that waits on you (dust, a blocked vent, a fan). A computer that
# reports none (a virtual machine) says so.
health_heat() {
  local h sensors="" fans=""
  for h in "$health_hwmon"/*; do
    [[ -d "$h" ]] || continue
    local chip name called; chip=$(cat "$h/name" 2>/dev/null || echo "")
    local f max=-1000000 lim=0 lab="" v c m
    for f in "$h"/temp*_input; do
      [[ -r "$f" ]] || continue
      v=$(cat "$f" 2>/dev/null || echo ""); [[ "$v" =~ ^-?[0-9]+$ ]] || continue
      if (( v > max )); then max=$v; lab=$(cat "${f%_input}_label" 2>/dev/null || echo ""); fi
      c=$(cat "${f%_input}_crit" 2>/dev/null || echo 0); m=$(cat "${f%_input}_max" 2>/dev/null || echo 0)
      [[ "$c" =~ ^[0-9]+$ ]] || c=0; [[ "$m" =~ ^[0-9]+$ ]] || m=0
      (( c > 0 && c < 150000 )) || c=0; (( m > 0 && m < 150000 )) || m=0
      local l=$c; (( l == 0 )) && l=$m
      if (( l > 0 )) && (( lim == 0 || l < lim )); then lim=$l; fi
    done
    if (( max > -1000000 )); then
      health_chip_word name called "$chip" "$lab"
      sensors+="$(jq -cn --arg w "$name" --arg called "$called" --argjson c "$(( (max + 500) / 1000 ))" --argjson l "$(( lim / 1000 ))" \
        '{what: $w, called: $called, c: $c, limit: $l, hot: ($c >= (if $l > 0 then $l - 5 else 95 end))}')"$'\n'
    fi
    for f in "$h"/fan*_input; do
      [[ -r "$f" ]] || continue
      v=$(cat "$f" 2>/dev/null || echo ""); [[ "$v" =~ ^[0-9]+$ ]] || continue
      lab=$(cat "${f%_input}_label" 2>/dev/null || echo "")
      [[ -n "$lab" && ! "$lab" =~ ^[Ff][Aa][Nn][0-9]*$ ]] || words -v lab "Fan"
      fans+="$(jq -cn --arg w "$lab" --argjson r "$v" '{what: $w, rpm: $r}')"$'\n'
    done
  done
  local s f2; s=$(health_list "$sensors" | jq -c 'sort_by(-.c)'); f2=$(health_list "$fans")
  local w say=()
  words -v w "Fans only"; say+=(--arg fansonly "$w")
  words -v w "Not reported"; say+=(--arg nothing "$w")
  words -v w "This computer does not report its temperatures: virtual machines and some desktops have no sensors to read"; say+=(--arg none "$w")
  words -v w "{what} is running hot, {n} °C: let air reach its vents, and close what keeps it busy"; say+=(--arg hot "$w")
  words -v w "Running cool: the warmest part is {what} at {n} °C"; say+=(--arg cool "$w")
  words -v w "The fans are turning; this computer reports no temperatures"; say+=(--arg turning "$w")
  jq -cn --argjson s "$s" --argjson f "$f2" "${say[@]}" "$health_say"'
    ($s | map(select(.hot))) as $hot
    | {id: "heat", title: "Temperatures and fans", glyph: "heat", sensors: ($s | map(del(.called))), fans: $f,
       status: (if ($s | length) == 0 and ($f | length) == 0 then "none" elif ($hot | length) > 0 then "waits" else "ok" end),
       word: (if ($s | length) > 0 then ($s[0].c | tostring) + " °C" elif ($f | length) > 0 then $fansonly else $nothing end),
       line: (if ($s | length) == 0 and ($f | length) == 0 then $none
              elif ($hot | length) > 0 then say("hot"; {what: $hot[0].what, n: $hot[0].c})
              elif ($s | length) > 0 then say("cool"; {what: $s[0].called, n: $s[0].c})
              else $turning end),
       figures: [], verbs: []}'
}
# health_chip_word <var> <var> <chip> <label>: a chip's name in words, as a heading and as it goes in a sentence:
# coretemp is "The processor" and "the processor", amdgpu "Graphics" and "the graphics", nvme "The disk".
health_chip_word() {
  case "$3" in
    coretemp|k10temp|zenpower|cpu_thermal|cpu*) words -v "$1" "The processor"; words -v "$2" "the processor" ;;
    amdgpu|radeon|nouveau|nvidia|i915|xe) words -v "$1" "Graphics"; words -v "$2" "the graphics" ;;
    nvme*) words -v "$1" "The disk"; words -v "$2" "the disk" ;;
    drivetemp) words -v "$1" "A disk"; words -v "$2" "a disk" ;;
    acpitz|thinkpad|dell_smm|asus*|hp*|applesmc) words -v "$1" "Inside the case"; words -v "$2" "the inside of the case" ;;
    iwlwifi*|ath*|mt7*) words -v "$1" "Wi-Fi"; words -v "$2" "the Wi-Fi" ;;
    pch_*) words -v "$1" "The chipset"; words -v "$2" "the chipset" ;;
    BAT*|battery) words -v "$1" "The battery"; words -v "$2" "the battery" ;;
    spd5118|jc42) words -v "$1" "The memory"; words -v "$2" "the memory" ;;
    *) if [[ -n "$4" || -n "$3" ]]; then printf -v "$1" '%s' "${4:-$3}"; printf -v "$2" '%s' "${4:-$3}"
       else words -v "$1" "A sensor"; words -v "$2" "a sensor"; fi ;;
  esac
}

# --- Memory and processor -----------------------------------------------------------------------------------------

# Memory from /proc/meminfo; how busy the processor is from /proc/stat between two looks; and what is using the most
# right now, from every process's own /proc/<pid>/stat between the same two looks, by name, so twenty browser
# processes are one line; what a process is called by its app's name, and Takumi's own in the language. The first look is the last call's when it was within half a minute (the window asks every
# few seconds), else one a moment ago (TAKUMI_HEALTH_TICK seconds, 0.5).
health_load() {
  local mem cores now prev="$health_run/procs" cur tick=${TAKUMI_HEALTH_TICK:-0.5} page hz
  mkdir -p "$health_run"
  mem=$(awk '/^MemTotal:/ { t = $2 } /^MemAvailable:/ { a = $2 } /^SwapTotal:/ { st = $2 } /^SwapFree:/ { sf = $2 }
             END { printf "%d %d %d %d", t * 1024, a * 1024, st * 1024, sf * 1024 }' "$health_proc/meminfo" 2>/dev/null || echo "0 0 0 0")
  cores=$(grep -c '^processor' "$health_proc/cpuinfo" 2>/dev/null || true); [[ "$cores" =~ ^[0-9]+$ ]] && (( cores > 0 )) || cores=1
  page=$(getconf PAGESIZE 2>/dev/null || echo 4096); hz=$(getconf CLK_TCK 2>/dev/null || echo 100)
  now=$(health_now)
  local was; was=$(head -n 1 "$prev" 2>/dev/null | cut -f2)
  if ! [[ "$was" =~ ^[0-9]+$ ]] || (( now - was > 30 || now < was )); then
    printf 'T\t%s\n%s\n' "$now" "$(health_proc_sample)" > "$prev.new"; mv "$prev.new" "$prev"
    sleep "$tick"
  fi
  cur=$(health_proc_sample)
  local out
  out=$( { cat "$prev"; echo "---"; echo "$cur"; } | awk -F '\t' -v page="$page" -v cores="$cores" -v hz="$hz" '
    $0 == "---" { second = 1; next }
    $1 == "T" { next }
    $1 == "CPU" { if (second) { cb = $2; ci = $3 } else { pb = $2; pi = $3 } next }
    !second { was[$1] = $3; next }
    { name = $2; t = $3; rss = $4 * page
      if (rss <= 0) next
      d = ($1 in was) ? t - was[$1] : 0; if (d < 0) d = 0
      used[name] += d; mem[name] += rss; n[name]++ }
    END {
      busy = cb - pb; idle = ci - pi; total = busy + idle
      pct = total > 0 ? int(busy * 100 / total + 0.5) : 0
      printf "CPU\t%d\n", pct
      # The time between the two looks, in ticks of all cores: what the processes used, as a share of it.
      for (k in used) printf "P\t%s\t%.4f\t%d\t%d\n", k, used[k], mem[k], n[k]
      printf "TICKS\t%s\n", total
    }')
  printf 'T\t%s\n%s\n' "$now" "$cur" > "$prev.new"; mv "$prev.new" "$prev"
  local pct ticks
  pct=$(awk -F '\t' '$1 == "CPU" { print $2 }' <<< "$out"); ticks=$(awk -F '\t' '$1 == "TICKS" { print $2 }' <<< "$out")
  local t a st sf
  read -r t a st sf <<< "$mem"
  local w say=()
  words_marks; say+=(--arg point "$words_point")
  words -v w "GB"; say+=(--arg gb "$w"); words -v w "MB"; say+=(--arg mb "$w"); words -v w "of {n}"; say+=(--arg of "$w")
  words -v w "Takumi desktop"; say+=(--arg desktop "$w"); words -v w "Windows (niri)"; say+=(--arg niri "$w")
  words -v w "Older apps (Xwayland)"; say+=(--arg older "$w"); words -v w "Sound"; say+=(--arg sound "$w")
  words -v w "Open and save dialogs"; say+=(--arg dialogs "$w"); words -v w "Terminal"; say+=(--arg terminal "$w")
  words -v w "An Electron app"; say+=(--arg electron "$w"); words -v w "File search"; say+=(--arg search "$w")
  words -v w "Unknown"; say+=(--arg unknown "$w"); words -v w "Memory {n}%"; say+=(--arg memory "$w")
  words -v w "This computer does not say how its memory is used"; say+=(--arg silent "$w")
  words -v w "Memory is nearly full: apps slow down while the computer makes room; close what you are not using"; say+=(--arg full "$w")
  words -v w "The processor is busy, {n}%"; say+=(--arg hard "$w")
  words -v w "The processor is busy, {n}%: {app} uses the most"; say+=(--arg hardest "$w")
  words -v w "Calm: the processor is {cpu}% busy and memory {memory}% used"; say+=(--arg calm "$w")
  awk -F '\t' '$1 == "P"' <<< "$out" | jq -Rsc --argjson ticks "${ticks:-0}" --argjson pct "${pct:-0}" --argjson t "$t" --argjson a "$a" \
    --argjson st "$st" --argjson sf "$sf" --argjson cores "$cores" "${say[@]}" "$health_say"'
    def size: if . >= 1e9 then [((. / 1e8 | floor) / 10 | tostring | sub("\\."; $point)), $gb] else [((. / 1e6 | floor) | tostring), $mb] end;
    def fix: {"Isolated Web Co": "Firefox", "Web Content": "Firefox", "WebExtensions": "Firefox", "Privileged Cont": "Firefox",
              "RDD Process": "Firefox", "Socket Process": "Firefox", "Utility Process": "Firefox", "firefox": "Firefox",
              "chromium": "Chromium", "chrome": "Chrome", "qs": $desktop, "quickshell": $desktop,
              "niri": $niri, "Xwayland": $older, "pipewire": $sound, "wireplumber": $sound,
              "pipewire-pulse": $sound, "nautilus": $dialogs, "foot": $terminal, "code": "Visual Studio Code",
              "electron": $electron, "thunderbird": "Thunderbird", "soffice.bin": "LibreOffice", "baloo_file": $search}[.] // .;
    [split("\n")[] | select(length > 0) | split("\t") | {name: (.[1] | fix), ticks: (.[2] | tonumber), mem: (.[3] | tonumber)}]
    | group_by(.name) | map({name: .[0].name, cpu: (if $ticks > 0 then ((map(.ticks) | add) * 100 / $ticks) else 0 end), mem: (map(.mem) | add)}) as $apps
    | ($apps | sort_by(-.cpu) | map(select(.cpu >= 1)) | .[:5] | map({what: .name, value: (.cpu | floor | tostring), unit: "%"})) as $busy
    | ($apps | sort_by(-.mem) | .[:5] | map({what: .name, value: (.mem | size | .[0]), unit: (.mem | size | .[1])})) as $big
    | (if $t > 0 then (($t - $a) * 100 / $t | floor) else 0 end) as $mp
    | (if $st > 0 then (($st - $sf) * 100 / $st | floor) else 0 end) as $sp
    | {id: "load", title: "Memory and processor", glyph: "chip", busy: $busy, big: $big, cpu: $pct, memPercent: $mp,
       status: (if $t == 0 then "none" elif $a * 10 < $t then "waits" else "ok" end),
       word: (if $t == 0 then $unknown else say("memory"; {n: $mp}) end),
       line: (if $t == 0 then $silent
              elif $a * 10 < $t then $full
              elif $pct >= 85 and ($busy | length) > 0 then say("hardest"; {n: $pct, app: $busy[0].what})
              elif $pct >= 85 then say("hard"; {n: $pct})
              else say("calm"; {cpu: $pct, memory: $mp}) end),
       figures: ([{label: "Processor", value: ($pct | tostring), unit: "%"},
                  {label: "Memory used", value: (($t - $a) | size | .[0]), unit: say("of"; {n: ($t | size | join(" "))})}]
                 + (if $st > 0 and $sp > 0 then [{label: "Swap used", value: ($sp | tostring), unit: "%"}] else [] end)
                 + [{label: "Cores", value: ($cores | tostring), unit: ""}]),
       verbs: []}'
}
# One look: "CPU <busy> <idle>" from /proc/stat, then "<pid> <name> <utime+stime> <rss pages>" for every process.
# A name can hold spaces and brackets: it is what lies between the first "(" and the last ")".
health_proc_sample() {
  awk '$1 == "cpu" { printf "CPU\t%d\t%d\n", $2 + $3 + $4 + $7 + $8 + $9, $5 + $6; exit }' "$health_proc/stat" 2>/dev/null || true
  # One cat for every process: one that ends between the listing and the read is skipped, not fatal.
  { cat "$health_proc"/[0-9]*/stat 2>/dev/null || true; } | awk '
    NF { o = index($0, "("); c = 0; for (i = length($0); i > 0; i--) if (substr($0, i, 1) == ")") { c = i; break }
         if (!o || !c) next
         name = substr($0, o + 1, c - o - 1); split(substr($0, c + 2), r, " ")
         # r[1] is the state; utime and stime are fields 14 and 15 of the line, so 12 and 13 here; rss is 24, here 22.
         printf "%s\t%s\t%d\t%d\n", substr($0, 1, o - 2), name, r[12] + r[13], r[22] }'
}

# --- Drives -------------------------------------------------------------------------------------------------------

# The disks inside (lsblk, which anyone may run; zram, loop, ram and nbd devices are disks to lsblk but not drives) and what each said of its own health the last time it was asked
# (takumi health disks keeps takumi drive health's answer; asking needs the password, so it is never done unasked).
# What is kept is the verdict and the figures, said afresh in the language of today (lib/drive.sh, drive_line); short is
# the same without the disk's name, for a row that already begins with it.
health_drives() {
  declare -F drive_line_args >/dev/null || . "$(dirname "${BASH_SOURCE[0]}")/drive.sh"
  local disks cached="[]" checked=""
  disks=$(lsblk -J -d -b -o NAME,SIZE,MODEL,TYPE,TRAN,ROTA,RM 2>/dev/null | jq -c '[.blockdevices[]? | select(.type == "disk" and (.name | test("^(zram|loop|ram|nbd)[0-9]") | not) and (.rm | tostring) != "true" and (.rm | tostring) != "1" and (.tran // "") != "usb")
           | {device: ("/dev/" + .name), model: ((.model // "") | sub(" +$"; "")), size: (.size | tonumber? // 0), spinning: ((.rota | tostring) == "true" or (.rota | tostring) == "1")}]' 2>/dev/null) || disks="[]"
  [[ -n "$disks" ]] || disks="[]"
  if [[ -s "$health_drives_file" ]] && jq -e '.disks | type == "array"' "$health_drives_file" >/dev/null 2>&1; then
    cached=$(jq -c .disks "$health_drives_file"); checked=$(jq -r '.checked // empty' "$health_drives_file")
  fi
  local ago="" w say=(); [[ "$checked" =~ ^[0-9]+$ ]] && ago=$(health_ago "$checked")
  words_marks; say+=(--arg point "$words_point")
  words -v w "TB"; say+=(--arg tb "$w"); words -v w "GB"; say+=(--arg gb "$w"); words -v w "MB"; say+=(--arg mb "$w")
  words -v w "Failing"; say+=(--arg failing "$w"); words -v w "Wearing out"; say+=(--arg wearing "$w")
  words -v w "Healthy"; say+=(--arg healthy "$w"); words -v w "Not asked yet"; say+=(--arg unasked "$w")
  words -v w "{line}. Back up now"; say+=(--arg save "$w")
  words -v w "Every disk that reports its health is healthy"; say+=(--arg every "$w")
  words -v w "{line} (asked {when})"; say+=(--arg asked "$w")
  words -v w "The disks say how worn they are when asked; asking needs your password"; say+=(--arg ask "$w")
  drive_line_args
  jq -cn --argjson d "$disks" --argjson kept "$cached" --arg ago "$ago" --argjson v "[$(health_verb "Ask the disks" drive true takumi health disks)]" "${say[@]}" "${drive_line_with[@]}" "$health_say$drive_line"'
    ($kept | map(if has("hours") then .line = drive_line else . end | .short = ((.name // "") as $n | .line | ltrimstr($n + " · ")))) as $c |
    def size: if . >= 1e12 then ((. / 1e11 | floor) / 10 | tostring | sub("\\."; $point)) + "\u00a0" + $tb elif . >= 1e9 then ((. / 1e9 | floor) | tostring) + "\u00a0" + $gb else ((. / 1e6 | floor) | tostring) + "\u00a0" + $mb end;
    ($d | map(. as $x | . + {bytes: $x.size, size: ($x.size | size), said: ([$c[] | . as $s | select($x.device == $s.device or ($x.device | startswith($s.device + "n")))][0] // null)})) as $list
    | ($c | map(select(.verdict == "failing"))) as $fail | ($c | map(select(.verdict == "worn"))) as $worn
    | {id: "drives", title: "Drives", glyph: "drive", disks: $list, checked: $ago, verbs: $v, figures: [],
       status: (if ($fail | length) > 0 then "failed" elif ($worn | length) > 0 then "waits" elif ($c | length) > 0 then "ok" else "none" end),
       word: (if ($fail | length) > 0 then $failing elif ($worn | length) > 0 then $wearing elif ($c | length) > 0 then $healthy else $unasked end),
       line: (if ($fail | length) > 0 then say("save"; {line: $fail[0].line})
              elif ($worn | length) > 0 then $worn[0].line
              elif ($c | length) > 0 then say("asked"; {line: (if ($c | length) == 1 then $c[0].line else $every end), when: $ago})
              else $ask end)}'
}

# --- Everything -----------------------------------------------------------------------------------------------------

health_area() {
  case "$1" in
    battery) health_battery ;; storage) health_storage ;; updates) health_updates ;; backups) health_backups ;;
    security) health_security ;; heat) health_heat ;; load) health_load ;; drives) health_drives ;;
    *) return 2 ;;
  esac
}

# health_json [area...]: the areas asked for (all of them without), and the summary over them: "All good", or how
# many need you, the ones that failed first.
health_json() {
  local a list="" w say=()
  words -v w "All good"; say+=(--arg good "$w"); words -v w "{name}: {why}"; say+=(--arg first "$w")
  (( $# )) || set -- $health_areas
  for a in "$@"; do list+="$(health_area "$a" 2>/dev/null || jq -cn --arg a "$a" '{id: $a, title: $a, status: "none", word: "", line: "", figures: [], verbs: []}')"$'\n'; done
  list=$(health_list "$list")
  # How many need you, by the language's own plural, and the area of the first, by its name in the language.
  local need title
  IFS=$'\x1f' read -r need title <<< "$(jq -r '(map(select(.status == "failed")) + map(select(.status == "waits"))) | [(length | tostring), (.[0].title // "")] | join("\u001f")' <<< "$list")"
  words_n -v w "$need" "{n} thing needs you" "{n} things need you"; say+=(--arg many "$w")
  words_as_is w "$title"; say+=(--arg title "$w")
  jq -c --argjson now "$(health_now)" "${say[@]}" "$health_say"'
    (map(select(.status == "failed")) + map(select(.status == "waits"))) as $need
    | {now: $now, areas: ., needs: ($need | length), failed: (map(select(.status == "failed")) | length),
       summary: (if ($need | length) == 0 then $good else $many end),
       first: (if ($need | length) == 0 then ""
               elif ($need[0].line | ascii_downcase | contains($title | ascii_downcase)) then $need[0].line   # it says so itself
               else say("first"; {name: $title, why: $need[0].line}) end),
       ids: (map(select(.status == "failed" or .status == "waits")) | map(.id))}' <<< "$list"
}

# health_words: the same in lines a person reads at a terminal or sends to someone helping, every name in the language.
health_words() {
  local j names='{}' k w say=()
  j=$(cat)
  if [[ -n "$(words_language)" ]]; then
    names=$(jq -r '[.areas[] | .title, .figures[]?.label] | unique[]' <<< "$j" |
      while IFS= read -r k; do words_as_is w "$k"; printf '%s\n%s\n' "$k" "$w"; done |
      jq -Rnc '[inputs] | [range(0; length; 2) as $i | {key: .[$i], value: .[$i + 1]}] | from_entries')
  fi
  words -v w "{name}: {why}"; say+=(--arg line "$w"); words -v w "Its limit is {n} °C"; say+=(--arg limit "$w")
  words -v w "rpm"; say+=(--arg rpm "$w"); words -v w "Not asked yet"; say+=(--arg unasked "$w")
  words -v w "Busiest right now"; say+=(--arg busy "$w"); words -v w "Using the most memory"; say+=(--arg big "$w")
  words -v w "{said}. {next}"; say+=(--arg "then" "$w"); words -v w "{list}, {next}"; say+=(--arg list "$w")
  words -v w "{n}%"; say+=(--arg percent "$w")
  jq -r --argjson names "$names" "${say[@]}" "$health_say"'
    def named: $names[.] // .;
    def listed: reduce .[] as $x (""; if . == "" then $x else . as $l | say("list"; {list: $l, next: $x}) end);
    def line($name; $why): "\n  " + say("line"; {name: $name, why: $why});
    def unit: if .unit == "%" then .value as $v | say("percent"; {n: $v}) elif .unit != "" then .value + " " + .unit else .value end;
    (. as $all | if .first != "" then say("then"; {said: $all.summary, next: $all.first}) else .summary end), "",
    (.areas[] | ((.title | named) + " · " + .word + "\n  " + .line
      + ([.figures[]? | line(.label | named; unit)] | join(""))
      + ([.checks[]? | line(.what; .words)] | join(""))
      + ([.sensors[]? | line(.what; . as $s | (.c | tostring) + " °C" | if $s.limit > 0 then . as $c | say("then"; {said: $c, next: say("limit"; {n: $s.limit})}) else . end)] | join(""))
      + ([.fans[]? | line(.what; (.rpm | tostring) + " " + $rpm)] | join(""))
      + (if (.busy // []) | length > 0 then line($busy; [.busy[] | .what + " " + unit] | listed) else "" end)
      + (if (.big // []) | length > 0 then line($big; [.big[] | .what + " " + unit] | listed) else "" end)
      + ([.disks[]? | line([(if .model != "" then .model else .device end), .size] | listed; if .said then .said.short else $unasked end)] | join(""))
      + (if .roomLine then "\n  " + .roomLine else "" end)
      + "\n"))' <<< "$j"
}
