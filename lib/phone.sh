#!/usr/bin/env bash
# The Phone app's work, through KDE Connect's D-Bus interface: what the phone offers, its texts, its notifications,
# its camera folder, copies into Pictures, and sharing the clipboard as you copy. Sourced after lib/share.sh (which
# has phone_bus, phone_prop, phone_pick and phone_start), by commands/phone/* and the Palette's phone rows. Sourced,
# not run; bash 3.2 (the tests use fakes on macOS). See docs/phone.md.

phone_path() { printf '/modules/kdeconnect/devices/%s%s' "$1" "${2:+/$2}"; }

# phone_ready [phone]: phone_id, phone_name and phone_near set to the phone a command acts on (lib/share.sh,
# phone_pick), KDE Connect started first. Fails when no phone is paired.
phone_ready() {
  phone_have && phone_start || return 1
  phone_pick "${1:-}"
}

# phone_window <here>: the Phone window's file, the checkout's own first.
phone_window() {
  local q
  for q in "$1/../../shell/apps/phone.qml" /usr/share/takumi/shell/apps/phone.qml; do
    [[ -f "$q" ]] && { (cd "$(dirname "$q")" && printf '%s/%s\n' "$(pwd -P)" "$(basename "$q")"); return 0; }
  done
  return 1
}
phone_sections="messages notifications photos send ring"

# phone_method <id> <plugin or -> <method> [signature args...]: a method of the device or of one of its plugins.
phone_method() {
  local id=$1 plugin=$2 m=$3 iface=org.kde.kdeconnect.device
  shift 3
  [[ $plugin == - ]] && plugin="" || iface+=".$plugin"
  phone_bus call org.kde.kdeconnect "$(phone_path "$id" "$plugin")" "$iface" "$m" "$@"
}

# phone_conv <id> <method> [signature args...]: the texts the daemon keeps for a phone (its conversations interface,
# on the device's own path).
phone_conv() {
  local id=$1 m=$2
  shift 2
  phone_bus call org.kde.kdeconnect "$(phone_path "$id")" org.kde.kdeconnect.device.conversations "$m" "$@"
}

# What KDE Connect calls each thing the window offers. ring, send and clipboard are what takumi phone ring, send and
# clipboard use; texts, notifications and photos are the window's own.
phone_plugin_of() {
  case "$1" in
    texts) echo kdeconnect_sms ;;
    notifications) echo kdeconnect_notifications ;;
    photos) echo kdeconnect_sftp ;;
    ring) echo kdeconnect_findmyphone ;;
    send) echo kdeconnect_share ;;
    clipboard) echo kdeconnect_clipboard ;;
    *) return 1 ;;
  esac
}
phone_features="texts notifications photos ring send clipboard"

# phone_plugins <id>: the plugins running for the phone now, one a line (it answers only while connected).
phone_plugins() { phone_method "$1" - loadedPlugins | jq -r '.data[0][]?' 2>/dev/null || true; }
# phone_supported <id>: what the phone said it can do when it connected, one a line.
phone_supported() {
  phone_bus get-property org.kde.kdeconnect "$(phone_path "$1")" org.kde.kdeconnect.device supportedPlugins | jq -r '.data[]?' 2>/dev/null || true
}

# phone_features_json <id>: {texts: "ok"|"off"|"no"|"unknown", …}. ok: it runs. off: the phone offers it and it is
# turned off for this computer (takumi phone feature <name> on). no: the phone does not offer it (an iPhone never
# offers texts or notifications; an Android phone without the permission). unknown: the phone is not connected.
phone_features_json() {
  local id=$1 loaded supported f p out="{}" v
  loaded=$(phone_plugins "$id"); supported=$(phone_supported "$id")
  for f in $phone_features; do
    p=$(phone_plugin_of "$f")
    if grep -qxF -- "$p" <<< "$loaded"; then v=ok
    elif [[ -z "$supported" ]]; then v=unknown
    elif grep -qxF -- "$p" <<< "$supported"; then v=off
    else v=no; fi
    out=$(jq -c --arg f "$f" --arg v "$v" '. + {($f): $v}' <<< "$out")
  done
  printf '%s\n' "$out"
}

# --- The clipboard as you copy ---

phone_config_dir() { printf '%s/kdeconnect/%s' "${XDG_CONFIG_HOME:-$HOME/.config}" "$1"; }
# KDE Connect's clipboard plugin sends each copy by itself unless autoShare is false in its settings file.
phone_clip_file() { printf '%s/kdeconnect_clipboard/config' "$(phone_config_dir "$1")"; }
phone_clip_auto() {
  local v
  v=$(awk -F= '/^\[/ { g = ($0 == "[General]") } g && $1 == "autoShare" { v = $2 } END { print v }' "$(phone_clip_file "$1")" 2>/dev/null || true)
  [[ "$v" != false ]]
}
# phone_ini_set <file> <key> <value>: the key under [General], the file's other lines kept.
phone_ini_set() {
  local f=$1 k=$2 v=$3 tmp
  mkdir -p "$(dirname "$f")"
  [[ -f "$f" ]] || printf '[General]\n' > "$f"
  grep -qx '\[General\]' "$f" || printf '\n[General]\n' >> "$f"
  tmp=$(mktemp "$f.XXXXXX")
  awk -v k="$k" -v v="$v" '
    /^\[/ { if (g && !done) { print k "=" v; done = 1 } g = ($0 == "[General]") }
    g && index($0, k "=") == 1 { if (!done) { print k "=" v; done = 1 } next }
    { print }
    END { if (!done) print k "=" v }' "$f" > "$tmp" && mv "$tmp" "$f"
}
# phone_reload <id> <plugin>: the plugin started again, so it reads its settings file again.
phone_reload() {
  phone_method "$1" - setPluginEnabled sb "$2" false >/dev/null || return 1
  phone_method "$1" - setPluginEnabled sb "$2" true >/dev/null
}

# --- Who a number is ---

# phone_book <id>: "last nine digits <tab> name" for each number in the contacts the phone shared (KDE Connect's
# contacts plugin keeps them as vCards). Nothing when it shared none: numbers then show as numbers.
phone_book() {
  local d="${XDG_DATA_HOME:-$HOME/.local/share}/kpeoplevcard/kdeconnect-$1"
  [[ -d "$d" ]] || return 0
  find "$d" -maxdepth 1 -name '*.vcf' -type f -print0 2>/dev/null | xargs -0 cat 2>/dev/null | tr -d '\r' | awk '
    /^FN[:;]/ { n = $0; sub(/^[^:]*:/, "", n) }
    /^TEL[:;]/ { t = $0; sub(/^[^:]*:/, "", t); gsub(/[^0-9]/, "", t); if (length(t) >= 5) tels[++k] = t }
    /^END:VCARD/ { for (i = 1; i <= k; i++) { s = length(tels[i]) - 8; if (s < 1) s = 1; if (n != "") print substr(tels[i], s) "\t" n } k = 0; n = "" }'
  return 0
}

# The jq that reads KDE Connect's text messages. A message comes as a D-Bus struct (busctl --json shows a variant
# as {type, data}): event, body, addresses (each a struct of one string), date in ms, type (1 received, 2 sent,
# 4 outbox, 5 failed, 6 queued), read, thread, uid, sub id, attachments.
phone_jq_msg='
def unv: if type == "object" and has("type") and has("data") then .data | unv else . end;
def msg: unv | {body: ((.[1] // "") | tostring), addresses: ((.[2] // []) | unv | map(unv | if type == "array" then .[0] else . end | unv | tostring)),
  time: (((.[3] // 0) | tonumber) / 1000 | floor), kind: (.[4] // 1), read: ((.[5] // 1) != 0), thread: (.[6] // 0), uid: (.[7] // 0),
  attachments: ((.[9] // []) | unv | length)};
def book: ($book | split("\n") | map(split("\t") | select(length == 2) | {key: .[0], value: .[1]}) | from_entries);
def who($b): (gsub("[^0-9]"; "")) as $d | if ($d | length) >= 5 then ($b[$d[-9:]] // .) else . end;
'

# phone_threads <id> [--refresh]: the phone's text conversations, newest first, one JSON a line: {thread, who,
# addresses, last, time, mine, read, failed}. The daemon keeps what the phone last sent; --refresh (or nothing kept
# yet) asks the phone for its threads and waits a moment for them. Fails when the phone does not answer.
phone_threads() {
  local id=$1 raw book _
  if [[ "${2:-}" == --refresh ]]; then phone_conv "$id" requestAllConversationThreads >/dev/null || return 1; fi
  raw=$(phone_conv "$id" activeConversations) || return 1
  if [[ "$(jq -r '.data[0] | length' <<< "$raw" 2>/dev/null)" == 0 && "${2:-}" != --refresh ]]; then
    phone_conv "$id" requestAllConversationThreads >/dev/null || true
    for _ in 1 2 3 4 5 6; do
      sleep "${TAKUMI_PHONE_WAIT:-0.5}"
      raw=$(phone_conv "$id" activeConversations) || return 1
      [[ "$(jq -r '.data[0] | length' <<< "$raw" 2>/dev/null)" == 0 ]] || break
    done
  fi
  book=$(phone_book "$id")
  jq -c --arg book "$book" "$phone_jq_msg"'
    book as $b
    | [.data[0][]? | msg] | sort_by(-.time) | .[]
    | {thread, addresses, who: (.addresses | map(who($b)) | join(", ")), last: .body, time, attachments,
       mine: (.kind != 1), read, failed: (.kind == 5)}' <<< "$raw" 2>/dev/null
}

# phone_thread <id> <thread> [count]: one conversation's messages, oldest first, one JSON a line: {uid, body, time,
# mine, failed, from, attachments}. The phone sends them as signals after it is asked (requestConversation), so this
# listens on the bus (busctl monitor) while it asks, until the daemon says the conversation is loaded, or 6 s.
phone_thread() {
  local id=$1 thread=$2 count=${3:-40} out pid book _ latest
  out=$(mktemp "${TMPDIR:-/tmp}/takumi-phone-thread.XXXXXX")
  busctl --user --json=short monitor --match="type='signal',interface='org.kde.kdeconnect.device.conversations'" > "$out" 2>/dev/null &
  pid=$!
  sleep "${TAKUMI_PHONE_LISTEN:-0.3}"
  if ! phone_conv "$id" requestConversation xii "$thread" 0 "$count" >/dev/null; then
    kill "$pid" 2>/dev/null || true; wait "$pid" 2>/dev/null || true; rm -f "$out"; return 1
  fi
  for _ in $(seq 1 30); do
    grep -q '"conversationLoaded"' "$out" 2>/dev/null && break
    sleep 0.2
  done
  kill "$pid" 2>/dev/null || true; wait "$pid" 2>/dev/null || true
  latest=$(phone_conv "$id" activeConversations 2>/dev/null || true)
  book=$(phone_book "$id")
  { jq -R -c 'fromjson? | select(.member == "conversationUpdated" or .member == "conversationCreated") | .payload.data[0]' "$out"
    if [[ -n "$latest" ]]; then jq -c '.data[0][]?' <<< "$latest" 2>/dev/null || true; fi; } |
    jq -s -c --arg book "$book" --argjson t "$thread" "$phone_jq_msg"'
      book as $b
      | map(msg | select(.thread == $t)) | unique_by(.uid) | sort_by(.time) | .[-('"$count"'):] | .[]
      | {uid, body, time, attachments, mine: (.kind != 1), failed: (.kind == 5), from: (if .kind == 1 then (.addresses[0] // "" | who($b)) else "" end)}'
  rm -f "$out"
}

# phone_reply <id> <thread> <text>: an answer in the conversation, through the phone's own texting. Older daemons
# without replyToConversation send it to the thread's one number through kdeconnect-cli --send-sms.
phone_reply() {
  local id=$1 thread=$2 text=$3 to
  phone_conv "$id" replyToConversation xsav "$thread" "$text" 0 >/dev/null && return 0
  to=$(phone_threads "$id" | jq -r --argjson t "$thread" 'select(.thread == $t) | .addresses | if length == 1 then .[0] else empty end' | head -n 1)
  [[ -n "$to" ]] || return 1
  kdeconnect-cli -d "$id" --send-sms "$text" --destination "$to" >/dev/null 2>&1
}

# --- Notifications the phone shows ---

phone_note_prop() {  # <id> <notification id> <property>
  phone_bus get-property org.kde.kdeconnect "$(phone_path "$1" "notifications/$2")" org.kde.kdeconnect.device.notifications.notification "$3" |
    jq -r '.data // empty' 2>/dev/null || true
}
# phone_notes <id>: what the phone shows now, newest first, one JSON a line: {id, app, title, text, dismissable}.
phone_notes() {
  local id=$1 ids n
  ids=$(phone_method "$id" notifications activeNotifications | jq -r '.data[0][]?' 2>/dev/null) || return 1
  [[ -n "$ids" ]] || return 0
  while IFS= read -r n; do
    [[ -n "$n" ]] || continue
    jq -cn --arg id "$n" --arg a "$(phone_note_prop "$id" "$n" appName)" --arg t "$(phone_note_prop "$id" "$n" title)" \
      --arg x "$(phone_note_prop "$id" "$n" text)" --arg k "$(phone_note_prop "$id" "$n" ticker)" --arg d "$(phone_note_prop "$id" "$n" dismissable)" \
      '{id: $id, app: $a, title: (if $t != "" then $t else $a end), text: (if $x != "" then $x elif $k != "" then $k else "" end), dismissable: ($d == "true")}'
  done <<< "$(printf '%s\n' "$ids" | awk '{ a[NR] = $0 } END { for (i = NR; i >= 1; i--) print a[i] }')"
}
phone_dismiss() {  # <id> <notification id>
  phone_bus call org.kde.kdeconnect "$(phone_path "$1" "notifications/$2")" org.kde.kdeconnect.device.notifications.notification dismiss >/dev/null
}

# --- The camera folder ---

# phone_camera <id>: the phone's camera folder on this computer, mounted through KDE Connect's SFTP plugin (sshfs).
# The folder KDE Connect names "Camera pictures", else DCIM/Camera under what it mounted. Fails when it cannot mount.
phone_camera() {
  local id=$1 mp dir
  [[ "$(phone_method "$id" sftp mountAndWait | jq -r '.data[0] // empty' 2>/dev/null)" == true ]] || return 1
  mp=$(phone_method "$id" sftp mountPoint | jq -r '.data[0] // empty' 2>/dev/null)
  [[ -n "$mp" && -d "$mp" ]] || return 1
  dir=$(phone_method "$id" sftp getDirectories | jq -r '.data[0] // {} | to_entries[] | select((.value | if type == "object" then .data else . end | tostring | ascii_downcase) | test("camera")) | .key' 2>/dev/null | head -n 1)
  if [[ -n "$dir" && -d "$dir" ]]; then printf '%s\n' "$dir"; return 0; fi
  for dir in "$mp/DCIM/Camera" "$mp"/*/DCIM/Camera "$mp/DCIM"; do
    [[ -d "$dir" ]] && { printf '%s\n' "$dir"; return 0; }
  done
  return 1
}
phone_media_re='\.(jpe?g|png|heic|heif|webp|gif|dng|mp4|mov|3gp|mkv|webm)$'
# phone_photos <folder>: the photos and videos in it, newest first, one JSON a line: {path, name, time, size, video}.
phone_photos() {
  local dir=$1 rows
  [[ -d "$dir" ]] || return 1
  if stat -c '%Y' "$dir" >/dev/null 2>&1; then
    rows=$(find "$dir" -maxdepth 1 -type f -exec stat -c '%Y	%s	%n' {} + 2>/dev/null || true)
  else
    rows=$(find "$dir" -maxdepth 1 -type f -exec stat -f '%m	%z	%N' {} + 2>/dev/null || true)
  fi
  [[ -n "$rows" ]] || return 0
  printf '%s\n' "$rows" | grep -iE "$phone_media_re" | sort -t "$(printf '\t')" -k1,1nr |
    jq -R -c 'split("\t") | {path: .[2], name: (.[2] | split("/") | last), time: (.[0] | tonumber), size: (.[1] | tonumber),
      video: (.[2] | ascii_downcase | test("\\.(mp4|mov|3gp|mkv|webm)$"))}'
}

# phone_pictures: the Pictures folder, as the person's own user-dirs say.
phone_pictures() {
  local p=""
  command -v xdg-user-dir >/dev/null && p=$(xdg-user-dir PICTURES 2>/dev/null || true)
  [[ -n "$p" && "$p" != "$HOME" ]] || p="$HOME/Pictures"
  printf '%s\n' "$p"
}
# phone_free_name <folder> <name>: the name, or "name (2).ext", "name (3).ext"… when it is taken: a copy never
# replaces a file.
phone_free_name() {
  local dir=$1 name=$2 base ext i=2
  [[ -e "$dir/$name" ]] || { printf '%s\n' "$name"; return 0; }
  if [[ "$name" == *.* && "$name" != .* ]]; then base=${name%.*}; ext=".${name##*.}"; else base=$name; ext=""; fi
  while [[ -e "$dir/$base ($i)$ext" ]]; do i=$((i + 1)); done
  printf '%s\n' "$base ($i)$ext"
}
