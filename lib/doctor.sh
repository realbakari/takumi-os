#!/usr/bin/env bash
# What takumi doctor looks at (docs/doctor.md). Sourced by commands/doctor/{main,fix,explain,ignore} after core.sh,
# power.sh, rooms.sh, setup.sh and wifi.sh; runs on bash 3.2 with jq. Every check here only looks. What mends is doctor_mend,
# and only takumi doctor fix calls it.
#
# A check says what it found with doc_say, one finding each:
#   ok      looked, and it is fine
#   know    worth knowing, and nothing you have to do
#   needs   needs you, or a fix
#   unsure  could not be looked at: never told as fine
# A check that does not apply (no battery, no sound tools) says nothing.
#
# ~/.local/state/takumi/doctor.txt    the last report in words, a line each
# ~/.local/state/takumi/doctor.json   the same for programs, with when each finding was first seen
# ~/.config/takumi/doctor-ignored     what you chose to hide: id <TAB> fingerprint <TAB> when. A finding whose
#                                     fingerprint is another one (it got worse, a new file) is told again. An amount
#                                     that moves a little every day (grew-<n>) is another one once it has doubled.
# ~/.local/state/takumi/disk-history.tsv   a line a day: when, the disk's size, used and free, in KiB
doctor_state="$HOME/.local/state/takumi"
doctor_ignored="$HOME/.config/takumi/doctor-ignored"
doctor_history="$doctor_state/disk-history.tsv"

doc_reset() { doc_id=(); doc_is=(); doc_text=(); doc_fix=(); doc_print=(); doc_why=(); doc_name=(); doc_after=(); doc_hid=(); }
# doc_say <id> <state> <sentence> [fix] [fingerprint] [evidence]: fix is what doctor_mend can do about it; evidence is
# "key=value;key=value", with nothing private in it (no network, file or app name).
doc_say() {
  local hid=0 text; words_as_is text "$3"
  if [[ "$2" == needs || "$2" == know ]] && doctor_may_hide "$1" && doctor_hidden "$1" "${5:-}"; then hid=1; fi
  doc_id+=("$1"); doc_is+=("$2"); doc_text+=("$text"); doc_fix+=("${4:-}"); doc_print+=("${5:-}"); doc_why+=("${6:-}")
  doc_name+=("${doc_private:-}"); doc_after+=(""); doc_hid+=("$hid"); doc_private=""
}
# Little space is never hidden, whatever the file says: files stop being saved.
doctor_may_hide() { [[ "$1" != storage ]]; }
doctor_hidden() {
  [[ -r "$doctor_ignored" ]] && awk -F '\t' -v i="$1" -v p="$2" '
    function grew(x) { return x ~ /^grew-[0-9]+$/ ? substr(x, 6) + 0 : -1 }
    $1 == i && ($2 == p || (grew(p) >= 0 && grew(p) < 2 * grew($2))) { f = 1 } END { exit !f }' "$doctor_ignored"
}
doc_sum() { cksum | cut -d ' ' -f 1; }

# --- The checks ---

doc_internet() {
  command -v nmcli >/dev/null || return 0
  local conn; conn=$(wifi_connectivity)
  if [[ "$conn" != full && "$(LC_ALL=C nmcli radio wifi 2>/dev/null || true)" == disabled ]]; then
    doc_say internet needs "Wi-Fi is off" wifi off "is=off"; return 0
  fi
  case "$conn" in
    full) doc_say internet ok "Online" ;;
    portal) doc_say internet needs "A sign-in page is in the way: Wi-Fi in Quick settings opens it" "" portal "is=sign-in" ;;
    limited) doc_say internet needs "Connected, but the internet does not answer: try another network, or restart the router" "" limited "is=no-internet" ;;
    none) doc_say internet needs "Not connected to a network: choose one in Quick settings, Wi-Fi" "" none "is=not-connected" ;;
    # NetworkManager is not running, or was told not to look.
    *) doc_say internet unsure "The internet connection could not be checked" ;;
  esac
}

# The start screen and the Lock type with the first of the system's keyboards. Setup used to write one without Latin
# letters there by itself (Russian, Greek, Arabic...), and a password in Latin letters could not be typed.
doc_keyboard() {
  declare -F setup_latin >/dev/null || return 0
  local l; l=$(sed -n 's/^XKBLAYOUT=//p' "${TAKUMI_ETC:-/etc}/vconsole.conf" 2>/dev/null | tr -d '"' | tail -n 1 || true)
  [[ -n "$l" ]] || return 0
  if setup_latin "${l%%,*}"; then doc_say keyboard ok "Your password can be typed when the computer starts and on the Lock"
  else doc_say keyboard needs "Your password cannot be typed when the computer starts or on the Lock: the keyboard there has no Latin letters" keyboard "$l" "first=no-latin-letters"; fi
}

doc_sound() {
  command -v wpctl >/dev/null || return 0
  local sink; sink=$(wpctl inspect @DEFAULT_AUDIO_SINK@ 2>/dev/null) || {
    doc_say sound needs 'No sound output: plug in speakers or headphones, or choose one with "sound"' sound none "is=no-output"; return 0; }
  # PipeWire's stand-in when it found no sound card: it takes the sound and plays it nowhere.
  if [[ "$sink" == *'node.name = "auto_null"'* ]]; then
    doc_say sound needs 'No sound card found: sound plays into nothing. "takumi hardware" shows what this computer has' "" card "is=no-card"
  elif [[ "$(wpctl get-volume @DEFAULT_AUDIO_SINK@ 2>/dev/null || true)" == *MUTED* ]]; then
    doc_say sound know "Sound works but is muted: the speaker mark in the Core, right button" "" muted "is=muted"
  else doc_say sound ok "Sound works"; fi
}

# doc_disk: the emptier of / and your home: "<size> <used> <free>" in KiB, or nothing when df does not answer.
doc_disk() { df -Pk / "$HOME" 2>/dev/null | awk 'NR > 1 && $4 ~ /^[0-9]+$/ && (m == "" || $4 + 0 < m + 0) { m = $4; s = $2 " " $3 " " $4 } END { if (s != "") print s }' || true; }
# Under 8 GiB an update refuses to start (commands/update/check-space).
doc_storage() {
  local size used free gib said week; read -r size used free <<< "$(doc_disk)" || true
  [[ "${free:-}" =~ ^[0-9]+$ ]] || { doc_say storage unsure "The space on the disk could not be checked"; return 0; }
  gib=$(( free / 1048576 )); week=$(doctor_week "$size" "$used")
  if (( gib < ${TAKUMI_UPDATE_MIN_GIB:-8} )); then
    words -v said 'Only {n} GB free: "Free up space" removes old downloads, older systems and old logs, and empties the Trash if you say so' n="$gib"
    doc_say storage needs "$said" space low "freeGiB=$gib;weekGiB=${week%% *}"
  else words -v said "{n} GB free" n="$gib"; doc_say storage ok "$said" "" "" "freeGiB=$gib;weekGiB=${week%% *}"; fi
  [[ -n "$week" ]] || return 0
  words -v said "The disk has filled by {n} GB since {day}" n="${week%% *}" day="$(words_day "${week#* }")"
  doc_say storage-week know "$said" "" "grew-${week%% *}" "grewGiB=${week%% *};since=${week#* }"
}
# doctor_week <size> <used>: "<GiB more> <since>" when the disk filled by 2 GiB and 3% of it or more in about a week.
# Compared with the day nearest a week ago, six to eight days back, and only on a disk of the same size.
doctor_week() {
  [[ -r "$doctor_history" ]] || return 0
  awk -F '\t' -v now="$(date +%s)" -v size="$1" -v used="$2" '
    NF == 4 && $1 ~ /^[0-9]+$/ && $3 ~ /^[0-9]+$/ && now - $1 >= 518400 && now - $1 <= 691200 && $2 > size * 0.99 && $2 < size * 1.01 {
      d = now - $1 - 604800; if (d < 0) d = -d; if (at == "" || d < best) { best = d; at = $1; was = $3 } }
    END { more = used - was; if (at != "" && more >= 2097152 && more >= size * 0.03) printf "%d %d", more / 1048576, at }' "$doctor_history"
}
# doctor_remember: today's line for the history, once a day (takumi health watch). Two hundred are kept.
doctor_remember() {
  local size used free last now tmp; now=$(date +%s)
  last=$(tail -n 1 "$doctor_history" 2>/dev/null | cut -f 1 || true)
  if [[ "$last" =~ ^[0-9]+$ ]] && (( now >= last && now - last < 72000 )); then return 0; fi
  read -r size used free <<< "$(doc_disk)" || true
  [[ "${size:-}" =~ ^[0-9]+$ && "${used:-}" =~ ^[0-9]+$ && "${free:-}" =~ ^[0-9]+$ ]] || return 0
  mkdir -p "$doctor_state"; tmp=$(mktemp "$doctor_history.XXXXXX") || return 0
  { tail -n 199 "$doctor_history" 2>/dev/null || true; printf '%s\t%s\t%s\t%s\n' "$now" "$size" "$used" "$free"; } > "$tmp"
  mv -f "$tmp" "$doctor_history"
}

# What Btrfs counted going wrong on the disk itself. The counts stay until somebody resets them, so hiding this hides
# these counts, and one more error brings it back.
doc_disk_errors() {
  local f sum any=no
  for f in "${TAKUMI_BTRFS_SYS:-/sys/fs/btrfs}"/*/devinfo/*/error_stats; do [[ -r "$f" ]] && any=yes; done
  [[ $any == yes ]] || return 0
  sum=$(cat "${TAKUMI_BTRFS_SYS:-/sys/fs/btrfs}"/*/devinfo/*/error_stats 2>/dev/null | awk '{ n += $2 } END { print n + 0 }')
  if [[ "$sum" != 0 ]]; then doc_say disk-errors needs "The disk made mistakes reading or saving: back up your files now" "" "$sum" "errors=$sum"
  else doc_say disk-errors ok "The disk reports no errors"; fi
}

# A USB drive or card, plugged in now, that the kernel had trouble with since the start.
doc_drives() {
  local kind dev v said names=$'\n'
  command -v journalctl >/dev/null && command -v udisksctl >/dev/null || return 0
  declare -F drive_ailing >/dev/null || . "$(dirname "${BASH_SOURCE[0]}")/drive.sh"
  while read -r kind dev; do
    [[ -n "$kind" ]] || continue
    v=$(drive_ails "$kind" "$dev"); [[ -n "$v" ]] || continue
    drive_read "$v"
    [[ "$names" != *$'\n'"$d_whole"$'\n'* ]] || continue
    names+="$d_whole"$'\n'
    if [[ $kind == failing ]]; then words -v said "{name} is failing: copy what matters off it now" name="$d_dname"; doc_private=$d_dname
    else words -v said "{name} has damaged folders, so nothing more is saved to it" name="$d_name"; doc_private=$d_name; fi
    doc_say "drive:${d_whole##*/}" needs "$said" "" "$kind" "is=$kind"
  done <<< "$(drive_ailing | LC_ALL=C sort)"   # failing before readonly: one line a drive, the worse of the two
}

doc_updates() {
  local last days said
  last=$(rooms_updated "${TAKUMI_PACMAN_LOG:-/var/log/pacman.log}")
  [[ -n "$last" ]] || { doc_say updates unsure "When this computer was last updated is not known"; return 0; }
  days=$(rooms_days "$last")
  if (( days > 30 )); then words -v said 'Last updated {n} days ago: "update" brings it up to date, in a new room' n="$days"; doc_say updates needs "$said" "" "$last" "days=$days"
  elif (( days < 0 )); then doc_say updates unsure "When this computer was last updated is not known"
  elif (( days == 0 )); then doc_say updates ok "Updated today"
  elif (( days == 1 )); then doc_say updates ok "Updated yesterday"
  else words -v said "Updated {n} days ago" n="$days"; doc_say updates ok "$said" "" "" "days=$days"; fi
}

# The kernel running has no modules left (it was updated in place): what is plugged in now finds no driver.
doc_kernel() {
  local d=${TAKUMI_MODULES_DIR:-/usr/lib/modules}
  [[ -d "$d" ]] && ! systemd-detect-virt -cq 2>/dev/null || return 0
  [[ -d "$d/$(uname -r)" ]] || doc_say restart needs "Restart to finish the last update: until then some devices may not work" "" "$(uname -r)"
}

# doc_unit_id <scope> <unit>: its id. What follows an @ can name an employer or a person: a number stands for it.
doc_unit_id() {
  local u=${2%.service}
  if [[ "$u" == *@?* ]]; then printf 'service:%s:%s@%s' "$1" "${u%%@*}" "$(printf '%s' "${u#*@}" | doc_sum)"; else printf 'service:%s:%s' "$1" "$u"; fi
}
doc_services() {
  local scope out u said bad=no heard=no up tab=$'\t'
  up=$(cut -d . -f 1 /proc/uptime 2>/dev/null || echo 0)
  for scope in system user; do
    if ! out=$(systemctl "--$scope" --failed --plain --no-legend 2>/dev/null); then continue; fi
    heard=yes
    while read -r u _; do
      [[ -n "$u" ]] || continue
      bad=yes; words -v said '{name} stopped working: "takumi system service {name}" says why' name="${u%.service}"
      [[ "$u" == *@?* ]] && { doc_private=${u#*@}; doc_private=${doc_private%.service}; }
      doc_say "$(doc_unit_id "$scope" "$u")" needs "$said" "" "$(systemctl "--$scope" show -p Result -p ExecMainStatus "$u" 2>/dev/null | doc_sum)" "scope=$scope;is=failed"
      doc_after[${#doc_id[@]}-1]=$(doctor_after "$scope" "$u")
    done <<< "$out"
    # One that fails at once and starts again is never "failed", and spends the battery for as long as it goes on. The
    # count is since it was first started, so one that has held for ten minutes since is well again.
    # shellcheck disable=SC2046  # one unit name per word
    while IFS=$tab read -r u n; do
      [[ -n "$u" ]] || continue
      bad=yes; words -v said '{name} keeps stopping and starting again: "takumi system service {name}" says why' name="${u%.service}"
      [[ "$u" == *@?* ]] && { doc_private=${u#*@}; doc_private=${doc_private%.service}; }
      doc_say "$(doc_unit_id "$scope" "$u")" needs "$said" "" "again-${#n}" "scope=$scope;is=restarting;restarts=$n"
    done < <(u=$(systemctl "--$scope" list-units --type=service --plain --no-legend 2>/dev/null | awk '{print $1}'); [[ -n "$u" ]] || exit 0
      systemctl "--$scope" show -p Id -p NRestarts -p ActiveState -p StateChangeTimestampMonotonic $(printf '%s\n' "$u") 2>/dev/null | awk -F= -v up="$up" '
        function out() { if (id != "" && n + 0 >= 10 && !(st == "active" && up - at / 1000000 > 600)) print id "\t" n; id = n = st = at = "" }
        $1 == "Id" { if (id != "") out(); id = $2 } $1 == "NRestarts" { n = $2 } $1 == "ActiveState" { st = $2 } $1 == "StateChangeTimestampMonotonic" { at = $2 }
        END { out() }')
  done
  [[ $bad == yes ]] && return 0
  if [[ $heard == yes ]]; then doc_say services ok "No service has failed"; else doc_say services unsure "The services could not be checked"; fi
}

# doctor_after <scope> <unit>: "<package> <when>" when the package a failed unit belongs to changed after it last
# started well and at most a day before it first failed: a coincidence is possible, and said. In any doubt, nothing.
# An update is made in a new room and used from its first start, so that start is the time that counts.
doctor_after() {
  local file pkg ver at room made staged first events
  command -v pacman >/dev/null && command -v journalctl >/dev/null || return 0
  file=$(systemctl "--$1" show -p FragmentPath --value "$2" 2>/dev/null) || return 0
  [[ "$file" == /usr/* ]] || return 0
  pkg=$(pacman -Qoq "$file" 2>/dev/null | head -n 1) && [[ -n "$pkg" ]] || return 0
  ver=$(LC_ALL=C pacman -Q "$pkg" 2>/dev/null | cut -d ' ' -f 2)
  at=$(awk '/^%INSTALLDATE%$/ { getline; print; exit }' "${TAKUMI_PACMAN_DB:-/var/lib/pacman/local}/$pkg-$ver/desc" 2>/dev/null) || return 0
  [[ "$at" =~ ^[0-9]+$ ]] || return 0
  room=$(rooms_current 2>/dev/null || true)
  if [[ -n "$room" ]]; then
    made=$(state_get "$room" created); staged=$(state_get "$room" staged)
    [[ -z "$made" ]] || made=$(rooms_epoch "$made"); [[ -z "$staged" ]] || staged=$(rooms_epoch "$staged")
    if [[ "$made" =~ ^[0-9]+$ && "$staged" =~ ^[0-9]+$ ]] && (( at >= made && at <= staged )); then
      first=$(timeout 3 journalctl -q --no-pager -o json _TRANSPORT=kernel -g '^Command line:' --output-fields=MESSAGE 2>/dev/null |
        jq -r --arg r "@rooms/$room" 'select(.MESSAGE | strings | test($r + "([^0-9-]|$)")) | .__REALTIME_TIMESTAMP | tonumber / 1e6 | floor' 2>/dev/null | head -n 1) || true
      [[ "$first" =~ ^[0-9]+$ ]] || return 0
      at=$first
    fi
  fi
  # When it started well (39f5…) and when it failed (d9b3…): systemd's own message ids, the same in every language.
  local key=UNIT; [[ "$1" == user ]] && key=USER_UNIT
  events=$(timeout 3 journalctl -q --no-pager -o json "$key=$2" MESSAGE_ID=39f53479d3a045ac8e11786248231fbf \
    + "$key=$2" MESSAGE_ID=d9b373ed55a64feb8242e02dbe79a49c --output-fields=MESSAGE_ID,JOB_RESULT 2>/dev/null) || return 0
  jq -rs --arg p "$pkg" --argjson at "$at" 'map({t: (.__REALTIME_TIMESTAMP | tonumber / 1e6 | floor), well: (.MESSAGE_ID | startswith("39f5")), r: (.JOB_RESULT // "done")})
    | map(select((.well | not) or .r == "done")) | (map(select(.well)) | last | .t) as $s
    | (if $s then [.[] | select((.well | not) and .t >= $s)] | first | .t else null end) as $o
    | if $o and $s < $at and $at <= $o and $o - $at <= 86400 then "\($p) \($at)" else empty end' <<< "$events" 2>/dev/null || true
}

# A phone paired in a system that had KDE Connect, now started in one without it (an older room, or KDE Connect was
# removed). KDE Connect's own list says whether one is paired; its service only says that pairing was once begun.
doc_phone() {
  systemctl --user is-enabled --quiet takumi-phone.service 2>/dev/null && ! command -v kdeconnectd >/dev/null || return 0
  grep -q '^\[' "${XDG_CONFIG_HOME:-$HOME/.config}/kdeconnect/trusted_devices" 2>/dev/null || return 0
  doc_say phone needs 'Your phone is paired, but KDE Connect is not in this system: "takumi phone pair" puts it back, "takumi phone forget" stops using it' "" gone
}

doc_clock() {
  command -v timedatectl >/dev/null || return 0
  local said; said=$(timedatectl show -p NTP -p NTPSynchronized 2>/dev/null || true)
  # Off is asked first: the kernel goes on calling the clock set until the next start, though nothing sets it any more.
  if grep -qx 'NTP=no' <<< "$said"; then doc_say clock needs "The clock is not set from the network" clock off "follows=no"
  elif grep -qx 'NTPSynchronized=yes' <<< "$said"; then doc_say clock ok "The clock is set from the internet"
  elif grep -qx 'NTP=yes' <<< "$said"; then doc_say clock know "The clock follows the internet, and has not heard from it yet" "" waits "follows=yes"
  else doc_say clock unsure "The clock could not be checked"; fi
}

# The batteries' health: each one, named by its place when the laptop has two.
doc_battery() {
  local bats=() b nth=0 full design health which said
  for b in "${TAKUMI_POWER_SUPPLY:-/sys/class/power_supply}"/BAT*; do
    [[ -r "$b/energy_full" && -r "$b/energy_full_design" ]] || [[ -r "$b/charge_full" && -r "$b/charge_full_design" ]] || continue
    [[ "$(cat "$b/present" 2>/dev/null || echo 1)" != 0 ]] || continue
    bats+=("$b")
  done
  for b in ${bats[@]+"${bats[@]}"}; do
    nth=$(( nth + 1 ))
    full=$(cat "$b/energy_full" 2>/dev/null || cat "$b/charge_full"); design=$(cat "$b/energy_full_design" 2>/dev/null || cat "$b/charge_full_design")
    (( design > 0 )) || continue
    health=$(( full * 100 / design ))
    which=one
    if (( ${#bats[@]} > 1 )); then if (( nth == 1 )); then which=first; else which=second; fi; fi
    if (( health < 70 )); then
      case $which in
        one) words -v said "The battery holds {percent}% of what it did when new: it lasts less, and can be replaced" percent="$health" ;;
        first) words -v said "The first battery holds {percent}% of what it did when new: it lasts less, and can be replaced" percent="$health" ;;
        *) words -v said "The second battery holds {percent}% of what it did when new: it lasts less, and can be replaced" percent="$health" ;;
      esac
      doc_say "battery:${b##*/}" needs "$said" "" "under-$(( health / 5 * 5 + 5 ))" "percent=$health"
    else
      case $which in
        one) words -v said "The battery holds {percent}% of what it did when new" percent="$health" ;;
        first) words -v said "The first battery holds {percent}% of what it did when new" percent="$health" ;;
        *) words -v said "The second battery holds {percent}% of what it did when new" percent="$health" ;;
      esac
      doc_say "battery:${b##*/}" ok "$said" "" "" "percent=$health"
    fi
  done
}

# Other versions of settings files, which pacman leaves beside the ones in use (pacman(8), .pacnew and .pacsave).
# doctor_leftover lists them; a folder only root may read is passed over.
doctor_leftover() { (find "${TAKUMI_ETC:-/etc}" -maxdepth 6 \( -name '*.pacnew' -o -name '*.pacsave' \) 2>/dev/null || true) | LC_ALL=C sort; }
doc_settings_files() {
  local files n first said; files=$(doctor_leftover); [[ -n "$files" ]] || return 0
  n=$(wc -l <<< "$files" | tr -d ' ')
  first=$(head -n 1 <<< "$files"); first=${first%.pac*}
  words_n -v said "$n" "An update left another version beside {file}: pacdiff shows the two and asks which to keep" \
    "Updates left another version beside {n} settings files, {file} first: pacdiff shows each pair and asks which to keep" file="$first"
  doc_private=$first
  doc_say settings-files needs "$said" "" "$(while IFS= read -r f; do printf '%s ' "$f"; cksum < "$f" 2>/dev/null || echo; done <<< "$files" | doc_sum)" "files=$n"
}

# Under a tenth left and programs already waiting for memory (the kernel's own measure, over a minute).
doc_memory() {
  local p=${TAKUMI_PROC:-/proc} left wait
  left=$(awk '$1 == "MemTotal:" { t = $2 } $1 == "MemAvailable:" { a = $2 } END { if (t > 0 && a != "") printf "%d", a * 100 / t }' "$p/meminfo" 2>/dev/null || true)
  wait=$(sed -n 's/^some .*avg60=\([0-9]*\).*/\1/p' "$p/pressure/memory" 2>/dev/null || true)
  [[ -n "$left" && -n "$wait" ]] || return 0
  if (( left < 10 && wait >= 10 )); then doc_say memory needs "Memory is nearly full, which makes everything slow: close some apps or tabs" "" low "leftPercent=$left"
  else doc_say memory ok "There is memory to spare" "" "" "leftPercent=$left"; fi
}

# The desktop's engine works with Qt's insides, so it is made for one version of Qt (quickshell's BUILD.md). It says
# itself which one it was made for and which one it found.
doc_desktop() {
  command -v quickshell >/dev/null || return 0
  local line; line=$(LC_ALL=C timeout 3 quickshell --version -v 2>/dev/null | grep -m 1 '^Qt: ' || true)
  [[ "$line" =~ ^Qt:\ ([0-9.]+)\ \(built\ against\ ([0-9.]+)\) ]] || return 0
  if [[ "${BASH_REMATCH[1]}" == "${BASH_REMATCH[2]}" ]]; then doc_say desktop ok "The desktop fits the system it runs on"
  else doc_say desktop know "The desktop was made for another version of a part it relies on (Qt): it may close unexpectedly until an update brings the two together" "" \
    "${BASH_REMATCH[1]}-${BASH_REMATCH[2]}" "qt=${BASH_REMATCH[1]};madeFor=${BASH_REMATCH[2]}"; fi
}

doc_backups() {
  local j when; j=$(takumi backup status --json 2>/dev/null) || return 0
  jq -e 'type == "object"' >/dev/null 2>&1 <<< "${j:-0}" || return 0
  if [[ "$(jq -r .setup <<< "$j")" != true ]]; then doc_say backups know "Backups are off: a lost or broken computer would take your files with it" "" off "is=off"; return 0; fi
  if [[ -n "$(jq -r '.problem // ""' <<< "$j")" ]]; then doc_say backups needs 'The last backup did not finish: "backup" says why' "" failed "is=failed"; return 0; fi
  when=$(jq -r '.when // empty' <<< "$j")
  if [[ "$when" =~ ^[0-9]+$ ]] && (( $(date +%s) - when > 7 * 86400 )); then doc_say backups needs "The last backup is more than a week old" "" "$when" "is=old"
  elif [[ "$when" =~ ^[0-9]+$ ]]; then doc_say backups ok "Your files are backed up"
  else doc_say backups know "Not backed up yet" "" never "is=never"; fi
}

# This computer's fixes, firmware the kernel looked for (docs/hardware.md), Secure Boot (docs/security.md): their
# libraries say "<state> <TAB> <sentence>". The sentence in English makes the id.
doc_lib() {  # <area> <function>
  local kind text id
  while IFS=$'\t' read -r kind text; do
    [[ -n "$text" ]] || continue
    case "$kind" in ok|know|needs|unsure) ;; *) continue ;; esac
    id=$1; [[ "$kind" == ok || "$kind" == unsure ]] || id="$1:$(printf '%s' "$text" | doc_sum)"
    doc_say "$id" "$kind" "$text" "" "$kind"
  done < <("$2" 2>/dev/null || true)
}

doctor_look() {
  doc_reset
  doc_internet; doc_keyboard; doc_sound; doc_storage; doc_disk_errors; doc_drives; doc_updates; doc_kernel; doc_services; doc_phone; doc_clock
  doc_battery; doc_memory; doc_settings_files; doc_desktop; doc_backups
  if declare -F hw_doctor >/dev/null; then doc_lib hardware hw_doctor; fi
  if declare -F security_doctor >/dev/null; then doc_lib secure-boot security_doctor; fi
}

# --- What was found, said and kept ---

# doctor_counts: how many of each, without the ones you hid, and the one to say first: what can cost you files comes
# before what is in the way, and that before the rest.
doctor_counts() {
  local i r best=99; doc_needs=0 doc_know=0 doc_unsure=0 doc_hidden=0 doc_first="" doc_first_know="" doc_fixable=0
  for i in "${!doc_id[@]}"; do
    if [[ ${doc_hid[$i]} == 1 ]]; then doc_hidden=$(( doc_hidden + 1 )); continue; fi
    case "${doc_is[$i]}" in
      unsure) doc_unsure=$(( doc_unsure + 1 )) ;;
      know) doc_know=$(( doc_know + 1 )); [[ -n "$doc_first_know" ]] || doc_first_know=${doc_text[$i]} ;;
      needs)
        doc_needs=$(( doc_needs + 1 )); [[ -z "${doc_fix[$i]}" ]] || doc_fixable=$(( doc_fixable + 1 ))
        case "${doc_id[$i]}" in disk-errors) r=1 ;; storage | keyboard | drive:*) r=2 ;; backups) r=3 ;; restart) r=4 ;; internet) r=5 ;; service:*) r=6 ;; sound | memory) r=7 ;; settings-files | battery:*) r=9 ;; *) r=8 ;; esac
        if (( r < best )); then best=$r; doc_first=${doc_text[$i]}; fi ;;
    esac
  done
}
# doctor_fine: true when the six things the short "All fine" names were each looked at and are fine.
doctor_fine() {
  local want i ok
  for want in internet sound storage updates services clock; do
    ok=no; for i in "${!doc_id[@]}"; do [[ "${doc_id[$i]}" == "$want" && "${doc_is[$i]}" == ok ]] && ok=yes; done
    [[ $ok == yes ]] || return 1
  done
}
# doctor_summary [how many were fixed]: the last sentence, in doc_said.
doctor_summary() {
  local fixed=${1:-0}
  if (( doc_needs )); then
    if (( fixed )); then words_n -v doc_said "$doc_needs" "Fixed {fixed}; {n} needs you: {first}" "Fixed {fixed}; {n} need you: {first}" fixed="$fixed" first="$doc_first"
    else words_n -v doc_said "$doc_needs" "{n} needs you: {first}" "{n} need you: {first}" first="$doc_first"; fi
  elif (( doc_unsure )); then words_n -v doc_said "$doc_unsure" "Nothing wrong was found, but {n} check could not run" "Nothing wrong was found, but {n} checks could not run"
  elif (( fixed )); then words -v doc_said "Fixed {n}; the rest is fine" n="$fixed"
  elif (( doc_know )); then words -v doc_said "All fine. Worth knowing: {first}" first="$doc_first_know"
  elif doctor_fine; then words_as_is doc_said "All fine: online, sound, space, updates, services and the clock"
  else words_as_is doc_said "All fine"; fi
}
# doctor_tell: a note for each finding, with what changed shortly before it, and how many you hid.
doctor_tell() {
  local i said
  for i in "${!doc_id[@]}"; do
    [[ ${doc_hid[$i]} == 0 ]] || continue
    core_note "${doc_text[$i]}"
    [[ -z "${doc_after[$i]}" ]] || core_note "$(words "It first failed within a day of an update to {name}. That may be a coincidence" name="${doc_after[$i]% *}")"
  done
  (( doc_hidden == 0 )) || { words_n -v said "$doc_hidden" "{n} hidden by you: takumi doctor ignore lists it" "{n} hidden by you: takumi doctor ignore lists them"; core_note "$said"; }
}

# doctor_json: the findings as JSON. For a reader who may be a model: no name, file or address in it.
doctor_json() {
  local i old="$doctor_state/doctor.json"; jq -e .findings "$old" >/dev/null 2>&1 || old=/dev/null
  for i in "${!doc_id[@]}"; do
    printf '%s\036%s\036%s\036%s\036%s\036%s\036%s\036%s\036%s\n' "${doc_id[$i]}" "${doc_is[$i]}" "${doc_text[$i]}" "${doc_fix[$i]}" "${doc_print[$i]}" "${doc_why[$i]}" "${doc_name[$i]}" "${doc_after[$i]}" "${doc_hid[$i]}"
  done | jq -Rnc --slurpfile old "$old" --argjson now "$(date +%s)" --arg said "$doc_said" --argjson n "[$doc_needs,$doc_know,$doc_unsure,$doc_hidden]" '
    ([$old[0].findings[]? | {key: .id, value: .firstSeen}] | from_entries) as $seen
    | [inputs | split("\u001e")] as $rows | ([$rows[][6] | select(. != "")] | unique) as $names
    | def quiet: reduce $names[] as $p (.; split($p) | join("…"));
    [$rows[] | . as $f |
      {id: $f[0], state: $f[1], sentence: ($f[2] | quiet), firstSeen: ($seen[$f[0]] // $now), fix: ($f[3] != ""), ignored: ($f[8] == "1"),
       evidence: ([$f[5] | split(";")[] | select(test("=.")) | capture("^(?<key>[^=]*)=(?<value>.*)$") | .value |= (tonumber? // .)] | from_entries),
       relatedChange: (if $f[7] == "" then null else ($f[7] | split(" ") | {package: .[0], when: (.[1] | tonumber)}) end), fingerprint: $f[4]}] as $all
    | {version: 1, now: $now, summary: ($said | quiet), needs: $n[0], worthKnowing: $n[1], unsure: $n[2], ignored: $n[3],
       fine: [$all[] | select(.state == "ok") | .id], findings: [$all[] | select(.state != "ok")]}'
}
# doctor_keep: the report in words and as JSON, each written whole or not at all.
doctor_keep() {
  local i tag tmp; mkdir -p "$doctor_state"
  doctor_found=$(doctor_json) || doctor_found=""
  tmp=$(mktemp "$doctor_state/doctor.XXXXXX") || return 0
  { printf 'takumi doctor, %s\n' "$(date '+%Y-%m-%d %H:%M')"
    for i in "${!doc_id[@]}"; do
      tag=${doc_is[$i]}; [[ ${doc_hid[$i]} == 0 ]] || tag=hidden
      printf '%-6s%s\n' "$tag " "${doc_text[$i]}"
    done; } > "$tmp"
  mv -f "$tmp" "$doctor_state/doctor.txt"
  [[ -n "$doctor_found" ]] || return 0
  tmp=$(mktemp "$doctor_state/doctor.XXXXXX") && printf '%s\n' "$doctor_found" > "$tmp" && mv -f "$tmp" "$doctor_state/doctor.json"
}

# --- Mending (takumi doctor fix) ---

# doctor_mend <what>: tries the one safe thing for it, looks again, and says so only when it helped: 0 mended.
doctor_mend() {
  local before after said
  case "$1" in
    wifi) nmcli radio wifi on >/dev/null 2>&1 || true; sleep "${TAKUMI_DOCTOR_WAIT:-4}"
      wifi_on || return 1; core_note "Wi-Fi was off; it is on again" ;;
    keyboard) printf 'yes\n' | takumi keys layout add us >/dev/null 2>&1 || return 1     # you asked for the fix; it asks for your password
      core_note "US English types your password now; Left Alt and Right Alt together switch to your own keyboard" ;;
    sound) systemctl --user restart wireplumber pipewire pipewire-pulse >/dev/null 2>&1 || true; sleep "${TAKUMI_DOCTOR_WAIT:-2}"
      wpctl inspect @DEFAULT_AUDIO_SINK@ >/dev/null 2>&1 || return 1; core_note "Sound had stopped; it is running again" ;;
    space) before=$(doc_disk); core_sudo "Making room on the disk needs your password" pacman -Sc --noconfirm >/dev/null 2>&1 || return 1
      after=$(doc_disk); before=${before##* } after=${after##* }
      (( ${after:-0} > ${before:-0} )) || return 1
      words -v said "Space was short; old downloaded packages were removed ({n} GB free now)" n="$(( after / 1048576 ))"; core_note "$said" ;;
    clock) core_sudo "Setting the clock from the network needs your password" timedatectl set-ntp true >/dev/null 2>&1 || return 1
      timedatectl show -p NTP -p NTPSynchronized 2>/dev/null | awk '$0 == "NTP=yes" { f = 1 } END { exit !f }' || return 1
      core_note "The clock now follows the network" ;;
    *) return 1 ;;
  esac
}
