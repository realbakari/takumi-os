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
# Nothing here asks for a password or writes outside the home folder and $XDG_RUNTIME_DIR.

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
  if (( s < 90 )); then echo "just now"
  elif (( s < 3600 )); then echo "$(( (s + 30) / 60 )) min ago"
  elif (( s < 86400 )); then echo "$(( (s + 1800) / 3600 )) h ago"
  elif (( s < 172800 )); then echo "yesterday"
  elif (( s < 60 * 86400 )); then echo "$(( s / 86400 )) days ago"
  else echo "on $(health_date "$1" '%-d %b %Y' | sed 's/^0//')"; fi
}

# health_size <bytes>: "41 GB", "1.5 TB", "820 MB", "12 kB", as the disk's maker counts (1000s), point whatever the language.
health_size() {
  LC_ALL=C awk -v b="${1:-0}" 'BEGIN {
    if (b >= 1e12) printf (b < 1e13 ? "%.1f TB" : "%.0f TB"), b / 1e12
    else if (b >= 1e9) printf (b < 1e10 ? "%.1f GB" : "%.0f GB"), b / 1e9
    else if (b >= 1e6) printf "%.0f MB", b / 1e6
    else printf "%.0f kB", (b < 1000 ? 1 : b / 1000) }'
}
# health_figsize <label> <bytes>: a figure of a size, its value and unit apart ("41", "GB"), so the unit is drawn dimmer.
health_figsize() { local s; s=$(health_size "$2"); health_fig "$1" "${s% *}" "${s#* }"; }

# health_fig <label> <value> [unit]: one figure, as JSON.
health_fig() { jq -cn --arg l "$1" --arg v "$2" --arg u "${3:-}" '{label: $l, value: $v, unit: $u}'; }
# health_verb <text> <glyph> <talk true|false> <argv...>: one verb, as JSON.
health_verb() {
  local t=$1 g=$2 k=$3; shift 3
  jq -cn --arg t "$t" --arg g "$g" --argjson k "$k" '{text: $t, glyph: $g, talk: $k, run: $ARGS.positional}' --args "$@"
}
# health_list <json lines>: a JSON array of them.
health_list() { if [[ -z "$1" ]]; then echo '[]'; else jq -cs . <<< "$1"; fi; }

# --- Battery ------------------------------------------------------------------------------------------------------

# The batteries now (lib/power.sh, power_cell_json and power_battery), the cycles, the charge limit, and what they held
# full once a day for two years (~/.local/state/takumi/battery-health.tsv, written by takumi power battery), drawn as a
# line of health over months. Under 70% of what it held new waits on you, as takumi doctor says.
health_battery() {
  local cell now pct=-1 status="" figs="" verbs="" st word line trend
  cell=$(power_cell_json 2>/dev/null || echo null)
  if [[ "$cell" == null || -z "$cell" ]]; then
    jq -cn '{id: "battery", title: "Battery", glyph: "battery", status: "none", word: "No battery",
      line: "This computer runs from the wall: it has no battery to look after", figures: [], verbs: [], trend: []}'
    return 0
  fi
  now=$(power_battery 2>/dev/null || true)
  if [[ -n "$now" ]]; then read -r pct status _ <<< "$now"; fi
  trend=$(health_battery_trend)
  local health wh design cycles limit
  health=$(jq -r .health <<< "$cell"); wh=$(jq -r .wh <<< "$cell"); design=$(jq -r .design <<< "$cell")
  cycles=$(jq -r .cycles <<< "$cell"); limit=$(jq -r .limit <<< "$cell")
  st=ok
  if (( health < 0 )); then word="${pct}%"; line="The battery does not say how much it holds compared with new"
  elif (( health < 70 )); then st=waits; word="${health}% health"
    line="The battery holds $health% of what it did when new: it lasts less, and can be replaced"
  else word="${health}% health"; line="The battery holds $health% of what it did when new"; fi
  [[ "$pct" =~ ^[0-9]+$ ]] && figs+="$(health_fig "Charge now" "$pct" "%")"$'\n'
  (( health >= 0 )) && figs+="$(health_fig "Health" "$health" "%")"$'\n'
  [[ "$wh" != -1 ]] && figs+="$(health_fig "Holds when full" "$wh" "of $design Wh")"$'\n'
  (( cycles > 0 )) && figs+="$(health_fig "Charge cycles" "$cycles" "")"$'\n'
  # Lifted to charge to full once, the limit comes back when the charger goes: the verb puts it back now.
  if [[ "$(jq -r .once <<< "$cell")" == true ]]; then
    verbs+="$(health_verb "Keep it at $(jq -r .kept <<< "$cell")% now" leaf true takumi power charge-limit "$(jq -r .kept <<< "$cell")")"$'\n'
  elif (( limit == 100 )); then verbs+="$(health_verb "Stop charging at 80%" leaf true takumi power charge-limit 80)"$'\n'
  elif (( limit > 0 )); then figs+="$(health_fig "Charging stops at" "$limit" "%")"$'\n'
    verbs+="$(health_verb "Charge to full once" bolt true takumi power charge-limit once)"$'\n'; fi
  jq -cn --arg st "$st" --arg w "$word" --arg l "$line" --argjson f "$(health_list "$figs")" --argjson v "$(health_list "$verbs")" \
    --argjson t "$trend" --argjson c "$cell" --arg s "${status:-unknown}" \
    '{id: "battery", title: "Battery", glyph: "battery", status: $st, word: $w, line: $l, figures: $f, verbs: $v,
      trend: $t, cell: $c, charging: ($s == "charging" or $s == "full"),
      trendNote: (if ($t | length) >= 2 then "" else "Takumi notes what the battery holds once a day; the line fills in over the coming weeks" end)}'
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
# check-space); under 5 GB takumi doctor removes old downloads by itself. Both wait on you.
health_storage() {
  local line size used free st=ok word sent figs="" verbs=""
  line=$(df -Pk / 2>/dev/null | awk 'NR == 2 { print $2, $3, $4 }') || line=""
  if [[ -z "$line" ]]; then
    jq -cn '{id: "storage", title: "Storage", glyph: "drive", status: "none", word: "Unknown", line: "The disk did not say how full it is", figures: [], verbs: []}'
    return 0
  fi
  read -r size used free <<< "$line"
  size=$(( size * 1024 )); used=$(( used * 1024 )); free=$(( free * 1024 ))
  local pct=0; (( size > 0 )) && pct=$(( used * 100 / size ))
  word="$(health_size "$free") free"
  if (( free < 5000000000 )); then st=waits; sent="Only $(health_size "$free") free: apps can stop saving, and updates cannot be prepared"
  elif (( free < 8000000000 )); then st=waits; sent="$(health_size "$free") free: updates need 8 GB to prepare the next system"
  else sent="$(health_size "$free") free of $(health_size "$size")"; fi
  figs+="$(health_figsize Free "$free")"$'\n'
  figs+="$(health_figsize Used "$used")"$'\n'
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
  add "The Trash" "$HOME/.local/share/Trash"
  add "Apps' caches" "$HOME/.cache"
  add "Flatpak apps" "$HOME/.local/share/flatpak"
  add "Downloaded updates" "$health_pacman_cache"
  health_list "$out" | jq -c 'sort_by(-.bytes) | .[:6]'
}

# --- Updates ------------------------------------------------------------------------------------------------------

# How many wait and whether a new system is ready (~/.local/state/takumi/updates.json, takumi update check), when the
# last update ran (pacman's log), the room in use and the one "Go back" would start (lib/rooms.sh).
health_updates() {
  local f="$health_state/updates.json" count="" checked="" ready=false important="" last="" days=-1 st=ok word line
  local figs="" verbs="" cur="" prev="" curl="" prevl="" rooms=false
  if [[ -s "$f" ]]; then
    count=$(jq -r '.count // empty' "$f" 2>/dev/null || true); checked=$(jq -r '.checked // empty' "$f" 2>/dev/null || true)
    important=$(jq -r '(.important // []) | if type == "array" then join(", ") else tostring end' "$f" 2>/dev/null || true)
  fi
  if declare -F updates_ready >/dev/null && updates_ready >/dev/null 2>&1; then ready=true; fi
  if [[ -r "$health_pacman_log" ]]; then
    last=$(grep -E 'starting full system upgrade' "$health_pacman_log" | tail -n 1 | sed -E 's/^\[([0-9-]+)T?.*/\1/' || true)
    if [[ "$last" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ ]]; then
      local then_s now_s today
      then_s=$(date -d "$last 00:00:00" +%s 2>/dev/null || date -j -f "%Y-%m-%d %H:%M:%S" "$last 00:00:00" +%s 2>/dev/null || echo 0)
      today=$(health_date "$(health_now)" %Y-%m-%d)
      now_s=$(date -d "$today 00:00:00" +%s 2>/dev/null || date -j -f "%Y-%m-%d %H:%M:%S" "$today 00:00:00" +%s 2>/dev/null || echo 0)
      (( then_s > 0 )) && days=$(( (now_s - then_s + 43200) / 86400 ))
    fi
  fi
  if declare -F rooms_current >/dev/null; then
    cur=$(rooms_current 2>/dev/null || true)
    if [[ -n "$cur" ]]; then
      rooms=true; curl=$(rooms_label "$cur" 2>/dev/null || echo "$cur")
      prev=$(health_previous_room "$cur"); [[ -n "$prev" ]] && prevl=$(rooms_label "$prev" 2>/dev/null || echo "$prev")
    fi
  fi
  local lastw=""
  if (( days == 0 )); then lastw="today"; elif (( days == 1 )); then lastw="yesterday"; elif (( days > 1 )); then lastw="$days days ago"; fi
  if [[ $ready == true ]]; then st=waits; word="Ready to restart"; line="A new system is ready: it starts the next time you restart"
    verbs+="$(health_verb "Restart now" restart true takumi power restart)"$'\n'
  elif (( days > 30 )); then st=waits; word="$days days old"; line="Last updated $days days ago: updating brings fixes and keeps it safe"
    verbs+="$(health_verb "Update" down true takumi update)"$'\n'
  elif [[ "$count" =~ ^[0-9]+$ ]] && (( count > 0 )); then
    if (( count == 1 )); then word="1 waiting"; else word="$count waiting"; fi
    line="$word${important:+, $important among them}; your system is not touched until you restart"
    line="$(tr '[:lower:]' '[:upper:]' <<< "${line:0:1}")${line:1}"
    verbs+="$(health_verb "Update" down true takumi update)"$'\n'
  elif [[ -n "$lastw" ]]; then word="Up to date"; line="Up to date: last updated $lastw"
  else word="Up to date"; line="Nothing is waiting to be updated"; fi
  [[ "$count" =~ ^[0-9]+$ ]] && figs+="$(health_fig Waiting "$count" "")"$'\n'
  if (( days >= 0 )); then figs+="$(health_fig "Last updated" "$days" "$([[ $days == 1 ]] && echo "day ago" || echo "days ago")")"$'\n'; fi
  [[ "$checked" =~ ^[0-9]+$ ]] && figs+="$(health_fig "Last looked" "$(health_ago "$checked")" "")"$'\n'
  verbs+="$(health_verb "Look for updates" search true takumi update check)"$'\n'
  if [[ -n "$prev" ]]; then verbs+="$(health_verb "Go back" history true takumi rollback)"$'\n'; fi
  jq -cn --arg st "$st" --arg w "$word" --arg l "$line" --argjson f "$(health_list "$figs")" --argjson v "$(health_list "$verbs")" \
    --argjson rooms "$rooms" --arg cur "$curl" --arg prev "$prevl" \
    '{id: "updates", title: "Updates", glyph: "restart", status: $st, word: $w, line: $l, figures: $f, verbs: $v,
      rooms: $rooms, room: $cur, previous: $prev,
      roomLine: (if $rooms then "You are on the system from " + $cur else "Updates happen in place on this computer: there is no earlier system to go back to" end),
      goBack: (if $prev != "" then "Going back starts the system from " + $prev + " at the next restart. Your files stay as they are, and the system you use now is kept, so you can come back to it." else "" end)}'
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
  jq -e 'type == "object"' >/dev/null 2>&1 <<< "${j:-0}" || j='{"setup":false,"state":"off","line":"Backups are off","detail":""}'
  if [[ "$(jq -r .setup <<< "$j")" != true ]]; then
    jq -cn --argjson v "[$(health_verb "Set up backups" drive true takumi backup setup)]" \
      '{id: "backups", title: "Backups", glyph: "history", status: "waits", word: "Off",
        line: "Backups are off: a lost or broken computer would take your files with it", figures: [], verbs: $v,
        detail: "Every hour, to a USB disk or a cloud, encrypted with a key only you have"}'
    return 0
  fi
  local state problem present place age=-1
  state=$(jq -r .state <<< "$j"); problem=$(jq -r '.problem // ""' <<< "$j"); present=$(jq -r '.present' <<< "$j"); place=$(jq -r '.place // ""' <<< "$j")
  when=$(jq -r '.when // empty' <<< "$j")
  [[ "$when" =~ ^[0-9]+$ ]] && age=$(( $(health_now) - when ))
  line=$(jq -r .line <<< "$j")
  if [[ $state == running ]]; then word="Backing up"
  elif [[ -n "$problem" ]]; then st=failed; word="Did not finish"; line="The last backup did not finish: $problem"
  elif [[ $state == never ]]; then st=waits; word="Not yet"; line="Not backed up yet"
  elif (( age > 7 * 86400 )); then st=waits; word="$(health_ago "$when")"; line="The last backup was $(health_ago "$when")"
  else word="$(health_ago "$when")"; fi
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
  local checks="" waits=0 fw enc sb lb lp
  fw=$(firewall_state 2>/dev/null || echo none)
  case "$fw" in
    on) checks+="$(health_check Firewall on "On: other devices cannot connect unless you allow an app" "")"$'\n' ;;
    restart) waits=$((waits + 1)); checks+="$(health_check Firewall waits "On now, but off after a restart" "$(health_verb "Keep it on" shield true takumi firewall on)")"$'\n' ;;
    off) waits=$((waits + 1)); checks+="$(health_check Firewall waits "Off: other devices can reach anything this computer offers" "$(health_verb "Turn on" shield true takumi firewall on)")"$'\n' ;;
    *) checks+="$(health_check Firewall none "Not installed" "")"$'\n' ;;
  esac
  enc=$(health_encrypted)
  case "$enc" in
    yes) checks+="$(health_check "Disk encryption" on "On: without your password the disk cannot be read" "")"$'\n' ;;
    no) checks+="$(health_check "Disk encryption" off "Off: anyone holding the disk can read your files. Encryption is chosen when Takumi is installed" "")"$'\n' ;;
    *) checks+="$(health_check "Disk encryption" none "Unknown" "")"$'\n' ;;
  esac
  sb=$(security_boot_state 2>/dev/null || echo none)
  case "$sb" in
    on) checks+="$(health_check "Secure Boot" on "On: the computer starts only what its keys signed" "")"$'\n' ;;
    off) checks+="$(health_check "Secure Boot" off "Off: the computer starts whatever is on the disk" "$(health_verb "Set up Secure Boot" shield true takumi security secure-boot)")"$'\n' ;;
    setup) checks+="$(health_check "Secure Boot" off "Ready for this computer's own keys" "$(health_verb "Finish setting up" shield true takumi security secure-boot)")"$'\n' ;;
    *) checks+="$(health_check "Secure Boot" none "This computer's firmware has none" "")"$'\n' ;;
  esac
  lb=$(power_lock_after battery 2>/dev/null || echo 10); lp=$(power_lock_after power 2>/dev/null || echo 20)
  if [[ "$lb" == 0 || "$lp" == 0 ]]; then
    waits=$((waits + 1))
    local w fixv
    if [[ "$lb" == 0 && "$lp" == 0 ]]; then w="Never: anyone passing can use it while you are away"; fixv=$(health_verb "Lock after 10 minutes" lock true takumi power when lock 10 battery)
    elif [[ "$lb" == 0 ]]; then w="Never on battery"; fixv=$(health_verb "Lock after 10 minutes" lock true takumi power when lock 10 battery)
    else w="Never when plugged in"; fixv=$(health_verb "Lock after 20 minutes" lock true takumi power when lock 20 power); fi
    checks+="$(health_check "Screen lock" waits "$w" "$fixv")"$'\n'
  else
    checks+="$(health_check "Screen lock" on "After $lb min on battery, $lp min plugged in" "")"$'\n'
  fi
  local st=ok word="All set" line good=()
  [[ "$fw" == on ]] && good+=("the firewall is on")
  [[ "$enc" == yes ]] && good+=("the disk is encrypted")
  [[ "$sb" == on ]] && good+=("Secure Boot is on")
  good+=("the screen locks by itself")
  line=${good[0]}
  if (( ${#good[@]} == 2 )); then line="${good[0]} and ${good[1]}"
  elif (( ${#good[@]} > 2 )); then line=$(printf '%s, ' "${good[@]:0:${#good[@]}-1}"); line="${line%, } and ${good[${#good[@]}-1]}"; fi
  line="$(tr '[:lower:]' '[:upper:]' <<< "${line:0:1}")${line:1}"
  if (( waits )); then st=waits; if (( waits == 1 )); then word="1 to look at"; else word="$waits to look at"; fi
    line=$(health_list "$checks" | jq -r '[.[] | select(.state == "waits")][0] | .what + ": " + .words'); fi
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
    local chip; chip=$(cat "$h/name" 2>/dev/null || echo "")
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
      sensors+="$(jq -cn --arg w "$(health_chip_word "$chip" "$lab")" --argjson c "$(( (max + 500) / 1000 ))" --argjson l "$(( lim / 1000 ))" \
        '{what: $w, c: $c, limit: $l, hot: ($c >= (if $l > 0 then $l - 5 else 95 end))}')"$'\n'
    fi
    for f in "$h"/fan*_input; do
      [[ -r "$f" ]] || continue
      v=$(cat "$f" 2>/dev/null || echo ""); [[ "$v" =~ ^[0-9]+$ ]] || continue
      lab=$(cat "${f%_input}_label" 2>/dev/null || echo "")
      fans+="$(jq -cn --arg w "${lab:-Fan}" --argjson r "$v" '{what: ($w | if test("^fan[0-9]*$"; "i") then "Fan" else . end), rpm: $r}')"$'\n'
    done
  done
  local s f2; s=$(health_list "$sensors" | jq -c 'sort_by(-.c)'); f2=$(health_list "$fans")
  jq -cn --argjson s "$s" --argjson f "$f2" '
    ($s | map(select(.hot))) as $hot
    | {id: "heat", title: "Temperatures and fans", glyph: "heat", sensors: $s, fans: $f,
       status: (if ($s | length) == 0 and ($f | length) == 0 then "none" elif ($hot | length) > 0 then "waits" else "ok" end),
       word: (if ($s | length) > 0 then ($s[0].c | tostring) + " °C" elif ($f | length) > 0 then "Fans only" else "Not reported" end),
       line: (if ($s | length) == 0 and ($f | length) == 0 then "This computer does not report its temperatures: virtual machines and some desktops have no sensors to read"
              elif ($hot | length) > 0 then ($hot[0].what + " is running hot, " + ($hot[0].c | tostring) + " °C: let air reach its vents, and close what keeps it busy")
              elif ($s | length) > 0 then "Running cool: the warmest part is " + ($s[0].what | ascii_downcase) + " at " + ($s[0].c | tostring) + " °C"
              else "The fans are turning; this computer reports no temperatures" end),
       figures: [], verbs: []}'
}
# A chip's name in words: coretemp is the processor, amdgpu the graphics, nvme a disk.
health_chip_word() {
  case "$1" in
    coretemp|k10temp|zenpower|cpu_thermal|cpu*) echo "The processor" ;;
    amdgpu|radeon|nouveau|nvidia|i915|xe) echo "Graphics" ;;
    nvme*) echo "The disk" ;;
    drivetemp) echo "A disk" ;;
    acpitz|thinkpad|dell_smm|asus*|hp*|applesmc) echo "Inside the case" ;;
    iwlwifi*|ath*|mt7*) echo "Wi-Fi" ;;
    pch_*) echo "The chipset" ;;
    BAT*|battery) echo "The battery" ;;
    spd5118|jc42) echo "Memory" ;;
    *) if [[ -n "$2" ]]; then echo "$2"; elif [[ -n "$1" ]]; then echo "$1"; else echo "A sensor"; fi ;;
  esac
}

# --- Memory and processor -----------------------------------------------------------------------------------------

# Memory from /proc/meminfo; how busy the processor is from /proc/stat between two looks; and what is using the most
# right now, from every process's own /proc/<pid>/stat between the same two looks, by name, so twenty browser
# processes are one line. The first look is the last call's when it was within half a minute (the window asks every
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
  awk -F '\t' '$1 == "P"' <<< "$out" | jq -Rsc --argjson ticks "${ticks:-0}" --argjson pct "${pct:-0}" --argjson t "$t" --argjson a "$a" \
    --argjson st "$st" --argjson sf "$sf" --argjson cores "$cores" '
    def size: if . >= 1e9 then ((. / 1e8 | floor) / 10 | tostring) + " GB" else ((. / 1e6 | floor) | tostring) + " MB" end;
    def fix: {"Isolated Web Co": "Firefox", "Web Content": "Firefox", "WebExtensions": "Firefox", "Privileged Cont": "Firefox",
              "RDD Process": "Firefox", "Socket Process": "Firefox", "Utility Process": "Firefox", "firefox": "Firefox",
              "chromium": "Chromium", "chrome": "Chrome", "qs": "Takumi desktop", "quickshell": "Takumi desktop",
              "niri": "Windows (niri)", "Xwayland": "Older apps (Xwayland)", "pipewire": "Sound", "wireplumber": "Sound",
              "pipewire-pulse": "Sound", "nautilus": "Open and save dialogs", "foot": "Terminal", "code": "Visual Studio Code",
              "electron": "An Electron app", "thunderbird": "Thunderbird", "soffice.bin": "LibreOffice", "baloo_file": "File search"}[.] // .;
    [split("\n")[] | select(length > 0) | split("\t") | {name: (.[1] | fix), ticks: (.[2] | tonumber), mem: (.[3] | tonumber)}]
    | group_by(.name) | map({name: .[0].name, cpu: (if $ticks > 0 then ((map(.ticks) | add) * 100 / $ticks) else 0 end), mem: (map(.mem) | add)}) as $apps
    | ($apps | sort_by(-.cpu) | map(select(.cpu >= 1)) | .[:5] | map({what: .name, value: (.cpu | floor | tostring), unit: "%"})) as $busy
    | ($apps | sort_by(-.mem) | .[:5] | map({what: .name, value: (.mem | size | split(" ")[0]), unit: (.mem | size | split(" ")[1])})) as $big
    | (if $t > 0 then (($t - $a) * 100 / $t | floor) else 0 end) as $mp
    | (if $st > 0 then (($st - $sf) * 100 / $st | floor) else 0 end) as $sp
    | {id: "load", title: "Memory and processor", glyph: "chip", busy: $busy, big: $big, cpu: $pct, memPercent: $mp,
       status: (if $t == 0 then "none" elif $a * 10 < $t then "waits" else "ok" end),
       word: (if $t == 0 then "Unknown" else "Memory " + ($mp | tostring) + "%" end),
       line: (if $t == 0 then "This computer does not say how its memory is used"
              elif $a * 10 < $t then "Memory is nearly full: apps slow down while the computer makes room; close what you are not using"
              elif $pct >= 85 then "The processor is busy, " + ($pct | tostring) + "%" + (if ($busy | length) > 0 then ": " + $busy[0].what + " uses the most" else "" end)
              else "Calm: the processor is " + ($pct | tostring) + "% busy and memory " + ($mp | tostring) + "% used" end),
       figures: ([{label: "Processor", value: ($pct | tostring), unit: "%"},
                  {label: "Memory used", value: ((($t - $a) | size) | split(" ")[0]), unit: ("of " + ($t | size))}]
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
health_drives() {
  local disks cached="[]" checked=""
  disks=$(lsblk -J -d -b -o NAME,SIZE,MODEL,TYPE,TRAN,ROTA,RM 2>/dev/null | jq -c '[.blockdevices[]? | select(.type == "disk" and (.name | test("^(zram|loop|ram|nbd)[0-9]") | not) and (.rm | tostring) != "true" and (.rm | tostring) != "1" and (.tran // "") != "usb")
           | {device: ("/dev/" + .name), model: ((.model // "") | sub(" +$"; "")), size: (.size | tonumber? // 0), spinning: ((.rota | tostring) == "true" or (.rota | tostring) == "1")}]' 2>/dev/null) || disks="[]"
  [[ -n "$disks" ]] || disks="[]"
  if [[ -s "$health_drives_file" ]] && jq -e '.disks | type == "array"' "$health_drives_file" >/dev/null 2>&1; then
    cached=$(jq -c .disks "$health_drives_file"); checked=$(jq -r '.checked // empty' "$health_drives_file")
  fi
  local ago=""; [[ "$checked" =~ ^[0-9]+$ ]] && ago=$(health_ago "$checked")
  jq -cn --argjson d "$disks" --argjson c "$cached" --arg ago "$ago" --argjson v "[$(health_verb "Ask the disks" drive true takumi health disks)]" '
    def size: if . >= 1e12 then ((. / 1e11 | floor) / 10 | tostring) + " TB" elif . >= 1e9 then ((. / 1e9 | floor) | tostring) + " GB" else ((. / 1e6 | floor) | tostring) + " MB" end;
    ($d | map(. as $x | . + {size: ($x.size | size), said: ([$c[] | . as $s | select($x.device == $s.device or ($x.device | startswith($s.device + "n")))][0] // null)})) as $list
    | ($c | map(select(.verdict == "failing"))) as $fail | ($c | map(select(.verdict == "worn"))) as $worn
    | {id: "drives", title: "Drives", glyph: "drive", disks: $list, checked: $ago, verbs: $v, figures: [],
       status: (if ($fail | length) > 0 then "failed" elif ($worn | length) > 0 then "waits" elif ($c | length) > 0 then "ok" else "none" end),
       word: (if ($fail | length) > 0 then "Failing" elif ($worn | length) > 0 then "Wearing out" elif ($c | length) > 0 then "Healthy" else "Not asked yet" end),
       line: (if ($fail | length) > 0 then $fail[0].line + ". Back up now"
              elif ($worn | length) > 0 then $worn[0].line
              elif ($c | length) > 0 then (if ($c | length) == 1 then $c[0].line else "Every disk that reports its health is healthy" end) + " (asked " + $ago + ")"
              else "The disks say how worn they are when asked; asking needs your password" end)}'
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
  local a list=""
  (( $# )) || set -- $health_areas
  for a in "$@"; do list+="$(health_area "$a" 2>/dev/null || jq -cn --arg a "$a" '{id: $a, title: $a, status: "none", word: "", line: "", figures: [], verbs: []}')"$'\n'; done
  health_list "$list" | jq -c --argjson now "$(health_now)" '
    (map(select(.status == "failed")) + map(select(.status == "waits"))) as $need
    | {now: $now, areas: ., needs: ($need | length), failed: (map(select(.status == "failed")) | length),
       summary: (if ($need | length) == 0 then "All good" elif ($need | length) == 1 then "1 thing needs you" else (($need | length | tostring) + " things need you") end),
       first: (if ($need | length) > 0 then (if ($need[0].line | ascii_downcase | startswith($need[0].title | ascii_downcase)) then $need[0].line else $need[0].title + ": " + $need[0].line end) else "" end),
       ids: (map(select(.status == "failed" or .status == "waits")) | map(.id))}'
}

# health_words: the same in lines a person reads at a terminal or sends to someone helping.
health_words() {
  jq -r '.summary + (if .first != "" then ". " + .first else "" end), "",
    (.areas[] | (.title + " · " + .word + "\n  " + .line
      + ([.figures[]? | "\n  " + .label + ": " + .value + (if .unit != "" then " " + .unit else "" end)] | join(""))
      + ([.checks[]? | "\n  " + .what + ": " + .words] | join(""))
      + ([.sensors[]? | "\n  " + .what + ": " + (.c | tostring) + " °C" + (if .limit > 0 then " (limit " + (.limit | tostring) + " °C)" else "" end)] | join(""))
      + ([.fans[]? | "\n  " + .what + ": " + (.rpm | tostring) + " rpm"] | join(""))
      + (if (.busy // []) | length > 0 then "\n  Busiest now: " + ([.busy[] | .what + " " + .value + "%"] | join(", ")) else "" end)
      + (if (.big // []) | length > 0 then "\n  Most memory: " + ([.big[] | .what + " " + .value + " " + .unit] | join(", ")) else "" end)
      + ([.disks[]? | "\n  " + (if .model != "" then .model else .device end) + ", " + .size + ": " + (if .said then .said.line else "not asked yet" end)] | join(""))
      + (if .roomLine then "\n  " + .roomLine else "" end)
      + "\n"))'
}
