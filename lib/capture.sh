#!/usr/bin/env bash
# Capturing the screen: recordings with the computer's sound, the microphone and the camera, and marking up
# screenshots. Sourced by commands/screen/*, not run; runs on bash 3.2 (the tests use fake tools on macOS).
# See docs/capture.md.
#
# A recording is known by $XDG_RUNTIME_DIR/takumi-recording, "<pid> <started, epoch seconds> <file>", which the
# Core reads for its recording mark. What it took in is beside it in takumi-recording.parts, one "<key> <value>" per
# line: sound, camera, and each module it loaded into the sound server. The last choice made in the Core is in
# ~/.config/takumi/capture.toml.

declare -F words >/dev/null || . "$(dirname "${BASH_SOURCE[0]}")/words.sh"
capture_run="${XDG_RUNTIME_DIR:-$HOME/.local/state/takumi}"
capture_marker="$capture_run/takumi-recording"
capture_parts="$capture_run/takumi-recording.parts"
capture_log="$capture_run/takumi-recording.log"
capture_config="$HOME/.config/takumi/capture.toml"
capture_mix_sink=takumi-recording
capture_pid=""

# capture_notice <takumi notice arguments...>: a notice in the Core; silent when the shell is not there.
capture_notice() { takumi notice "$@" >/dev/null 2>&1 || true; }

# True while a recording runs.
capture_running() {
  local pid=""
  [[ -r "$capture_marker" ]] && read -r pid _ < "$capture_marker" && [[ -n "$pid" ]] && kill -0 "$pid" 2>/dev/null
}

# Where recordings go (Videos/Recordings) and where niri saves screenshots (screenshot-path in
# config/niri/takumi/defaults.kdl: ~/Pictures/Screenshots).
capture_videos() {
  local dir
  dir=$(xdg-user-dir VIDEOS 2>/dev/null || true)
  [[ -n "$dir" && "$dir" != "$HOME" ]] || dir="$HOME/Videos"
  printf '%s/Recordings\n' "$dir"
}
capture_shots() { printf '%s/Pictures/Screenshots\n' "$HOME"; }

# capture_saved <sound|camera>: the last choice made in the Core. Sound is none, computer, mic or both; the
# camera yes or no. Before any choice: none and no.
capture_saved() {
  local v=""
  [[ -f "$capture_config" ]] && v=$(sed -n "s/^$1 *= *\"\{0,1\}\([a-z]*\).*/\1/p" "$capture_config" | head -n 1)
  case "$1:$v" in
    sound:none | sound:computer | sound:mic | sound:both) printf '%s\n' "$v" ;;
    sound:*) echo none ;;
    camera:true) echo yes ;;
    *) echo no ;;
  esac
}

# capture_save <sound> <yes|no>: the choice, written whole.
capture_save() {
  mkdir -p "${capture_config%/*}"
  {
    printf '# Screen recordings: what the last one took in, as chosen in the Core. See docs/capture.md.\n'
    printf 'sound = "%s"   # none | computer | mic | both\n' "$1"
    printf 'camera = %s\n' "$([[ $2 == yes ]] && echo true || echo false)"
  } > "$capture_config.tmp"
  mv "$capture_config.tmp" "$capture_config"
}

# capture_words <sound> <yes|no>: the choice, as the Core says it, in the person's language.
capture_words() {
  case "$1:$2" in
    none:no) words "No sound" ;;
    computer:no) words "Computer sound" ;;
    mic:no) words "Your microphone" ;;
    both:no) words "Computer sound and microphone" ;;
    none:yes) words "Your camera, no sound" ;;
    computer:yes) words "Computer sound and your camera" ;;
    mic:yes) words "Your microphone and camera" ;;
    *) words "Sound, microphone and camera" ;;
  esac
}

# The output in use, by its sound-server name (its monitor is "<name>.monitor"), and the microphone in use.
# With no microphone the sound server offers an output's monitor in its place: that is no microphone.
capture_sink() { LC_ALL=C pactl get-default-sink 2>/dev/null || true; }
capture_mic() {
  local s
  s=$(LC_ALL=C pactl get-default-source 2>/dev/null || true)
  case "$s" in "" | *.monitor | auto_null*) return 0 ;; esac
  printf '%s\n' "$s"
}

# capture_mix <output> <microphone>: a private output that the computer's sound and the microphone both play
# into, so wf-recorder, which records one sound source, takes them together and in step with the picture.
# Prints the modules it loaded, one per line, in the order to unload them.
capture_mix() {
  local null a="" b=""
  null=$(LC_ALL=C pactl load-module module-null-sink "sink_name=$capture_mix_sink" sink_properties=device.description=Recording \
         rate=48000 channels=2 2>/dev/null) || return 1
  # Let PipeWire negotiate a common buffer under load. A fixed loopback delay
  # can shorten the mixed audio before it even reaches the recorder.
  if a=$(LC_ALL=C pactl load-module module-loopback "source=$1.monitor" "sink=$capture_mix_sink" \
           source_dont_move=true sink_dont_move=true 2>/dev/null) &&
     b=$(LC_ALL=C pactl load-module module-loopback "source=$2" "sink=$capture_mix_sink" \
           source_dont_move=true sink_dont_move=true 2>/dev/null); then
    printf '%s\n%s\n%s\n' "$b" "$a" "$null"
    return 0
  fi
  capture_unload "$a" "$null"
  return 1
}

# capture_unload <module...>: takes them out of the sound server.
capture_unload() {
  local m
  for m in "$@"; do [[ -n "$m" ]] && LC_ALL=C pactl unload-module "$m" >/dev/null 2>&1; done
  return 0
}

# Modules a recording that ended badly left behind (anything naming the private output), newest first.
capture_unmix_stale() {
  local ids
  ids=$(LC_ALL=C pactl list short modules 2>/dev/null | awk -F '\t' -v s="$capture_mix_sink" 'index($3, s) { print $1 }' | sort -rn) || true
  [[ -z "$ids" ]] && return 0
  # shellcheck disable=SC2086 # one module id per word
  capture_unload $ids
}

# True when a camera is here: a video device that captures, as udev's v4l_id says (a laptop also lists
# metadata devices that are no camera).
# capture_camera_device prints the first such device ("/dev/video0").
capture_camera() { capture_camera_device >/dev/null; }
capture_camera_device() {
  local d caps
  for d in "${TAKUMI_DEV:-/dev}"/video*; do
    [[ -e "$d" ]] || continue
    caps=$(udevadm info --query=property --name="$d" 2>/dev/null | sed -n 's/^ID_V4L_CAPABILITIES=//p') || true
    [[ "$caps" == *:capture:* ]] && { printf '%s\n' "$d"; return 0; }
  done
  return 1
}

# capture_camera_show <x> <y> <width> <height>: the camera bubble in a corner of that area, in the layout's
# coordinates (shell/Core/CameraBubble.qml, through the shell's "camera" IPC target). False when the shell cannot
# show it: no shell, or a shell without Qt Multimedia, which answers "false". capture_camera_hide: gone.
capture_camera_show() {
  local said
  said=$(qs -c takumi ipc --any-display call camera place "$@" 2>/dev/null) || return 1
  [[ "$said" != *false* ]]
}
capture_camera_hide() { qs -c takumi ipc --any-display call camera hide >/dev/null 2>&1 || true; }

# capture_numbers <"x,y WxH">: the four numbers of slurp's geometry, "x y w h".
capture_numbers() {
  local re='^(-?[0-9]+),(-?[0-9]+) ([1-9][0-9]*)x([1-9][0-9]*)$'
  [[ "$1" =~ $re ]] || return 1
  printf '%s %s %s %s\n' "${BASH_REMATCH[1]}" "${BASH_REMATCH[2]}" "${BASH_REMATCH[3]}" "${BASH_REMATCH[4]}"
}

# The screen in front: its name, a tab, and where it is in the layout as "x,y WxH".
capture_focused_output() {
  niri msg -j focused-output 2>/dev/null |
    jq -r 'select(.name != null and .logical != null)
           | [.name, "\(.logical.x),\(.logical.y) \(.logical.width)x\(.logical.height)"] | @tsv' 2>/dev/null || true
}

# capture_spawn <log> <command...>: starts it on its own, out of this terminal's or the Core's reach; its pid in
# capture_pid. A background job of a script leads no process group, so setsid runs it in place: the pid is its own.
capture_spawn() {
  local log=$1; shift
  if command -v setsid >/dev/null; then setsid "$@" </dev/null >"$log" 2>&1 &
  else "$@" </dev/null >"$log" 2>&1 & fi
  capture_pid=$!
}

# capture_detach <seconds> <command...>: runs it that much later, on its own and not as a conversation, so a
# command the Core started can finish (and the Core close) before the work begins.
capture_detach() {
  local wait=$1; shift
  if command -v setsid >/dev/null; then
    TAKUMI_CORE="" setsid sh -c 'sleep "$1"; shift; exec "$@"' sh "$wait" "$@" </dev/null >/dev/null 2>&1 &
  else
    TAKUMI_CORE="" sh -c 'sleep "$1"; shift; exec "$@"' sh "$wait" "$@" </dev/null >/dev/null 2>&1 &
  fi
}

# capture_loudness <file>: the recording's sound brought to an even loudness, in place: EBU R128 at -16 LUFS,
# the level podcasts and video sites play at. It is measured first and then moved as one straight gain, so quiet
# and loud moments keep their difference. The picture is copied untouched. Leaves the file alone on any failure,
# and when there is nothing to measure (silence).
capture_loudness() {
  local f=$1 m i tp lra th off v tmp num='^-?[0-9]+(\.[0-9]+)?$'
  command -v ffmpeg >/dev/null || return 1
  m=$(ffmpeg -hide_banner -nostdin -i "$f" -map 0:a:0 -af loudnorm=I=-16:TP=-1.5:LRA=11:print_format=json -f null - 2>&1 |
      sed -n '/^{/,/^}/p') || return 1
  read -r i tp lra th off <<< "$(jq -r '[.input_i, .input_tp, .input_lra, .input_thresh, .target_offset] | map(tostring) | join(" ")' <<< "$m" 2>/dev/null)"
  for v in "$i" "$tp" "$lra" "$th" "$off"; do [[ "$v" =~ $num ]] || return 1; done
  tmp="${f%/*}/.${f##*/}.even.mp4"
  if ffmpeg -hide_banner -nostdin -loglevel error -y -i "$f" -map 0 -c copy -c:a aac -b:a 192k -ar 48000 \
       -af "loudnorm=I=-16:TP=-1.5:LRA=11:measured_I=$i:measured_TP=$tp:measured_LRA=$lra:measured_thresh=$th:offset=$off:linear=true" \
       -movflags +faststart "$tmp" </dev/null && [[ -s "$tmp" ]]; then
    mv -f "$tmp" "$f"
    return 0
  fi
  rm -f "$tmp"
  return 1
}

# The newest screenshot niri saved, leaving out marked-up copies; nothing when there is none.
capture_newest_shot() {
  local f newest=""
  for f in "$(capture_shots)"/*.png; do
    [[ -f "$f" && "$f" != *" marked.png" ]] || continue
    if [[ -z "$newest" || "$f" -nt "$newest" ]]; then newest=$f; fi
  done
  [[ -z "$newest" ]] || printf '%s\n' "$newest"
}

# capture_marked_name <picture>: where its marked-up copy goes: beside it, "<name> marked.png".
capture_marked_name() {
  local name=${1##*/}
  printf '%s marked.png\n' "${1%"$name"}${name%.*}"
}

# capture_wait_shot <path or ""> <newest before> <seconds>: the screenshot niri is saving, once it is whole (the
# same size twice in a row). With a path, that file; without (a niri that takes no --path), any newer one.
capture_wait_shot() {
  local want=$1 before=$2 n=$(( $3 * 5 )) f size last="" previous=""
  while (( n > 0 )); do
    n=$((n - 1))
    if [[ -n "$want" ]]; then f=$want; else f=$(capture_newest_shot); [[ "$f" != "$before" ]] || f=""; fi
    if [[ -n "$f" && -f "$f" && -s "$f" ]] && size=$(wc -c < "$f" | tr -d ' '); then
      [[ "$f" == "$previous" && "$size" == "$last" ]] && { printf '%s\n' "$f"; return 0; }
      previous=$f; last=$size
    else
      previous=""
    fi
    sleep 0.2
  done
  return 1
}

# capture_markup <picture>: opens it in satty to mark up. Enter or Esc keeps the work: the marked-up copy is
# saved beside the picture and copied, as are the toolbar's copy and save; closing the window leaves nothing.
# Prints the copy's path when one was saved; returns 1 when nothing was.
capture_markup() (
  local in=$1 out tmp
  out=$(capture_marked_name "$in")
  # Keep the last good copy until the editor finishes a new one.
  tmp=$(mktemp -d "$(dirname "$out")/.takumi-markup.XXXXXXXX") || return 1
  trap 'rm -f "$tmp/marked.png"; rmdir "$tmp"' EXIT
  # satty reads its output name as a date pattern: a % in a file name is written %%.
  satty --filename "$in" --output-filename "$(printf '%s' "$tmp/marked.png" | sed 's/%/%%/g')" \
    --copy-command wl-copy --save-after-copy --early-exit all \
    --actions-on-enter save-to-clipboard,save-to-file,exit \
    --actions-on-escape save-to-clipboard,save-to-file,exit \
    --initial-tool arrow --disable-notifications </dev/null >/dev/null 2>&1 || return 1
  [[ -s "$tmp/marked.png" && ! -d "$out" ]] || return 1
  mv -f "$tmp/marked.png" "$out" || return 1
  printf '%s\n' "$out"
)

# ---- The camera's look: brightness and warmth, set on the camera itself (V4L2 controls through v4l2-ctl,
# https://www.linuxtv.org/downloads/v4l-dvb-apis/userspace-api/v4l/control.html), so every app that opens it
# (a call in the browser, the bubble, Record me) sees the same picture. Both are said from 0 to 100, mapped onto
# the camera's own range; warmth is the white balance's colour temperature, warmer as it rises, or "auto" (the
# camera's own white balance). Brightness "auto" is the camera's default. What you chose is kept in
# ~/.config/takumi/camera.toml and put back at login and whenever the bubble starts the camera: a camera forgets
# its controls when it is unplugged or the computer sleeps.
capture_look_file="$HOME/.config/takumi/camera.toml"

# capture_look_ctrls <device>: the camera's controls, one "<name> <min> <max> <default> <value>" per line
# (bool controls: 0 1 <default> <value>), from v4l2-ctl --list-ctrls.
capture_look_ctrls() {
  v4l2-ctl -d "$1" --list-ctrls 2>/dev/null | awk '
    $2 ~ /^0x/ && ($3 == "(int)" || $3 == "(bool)") {
      mn = 0; mx = 1; df = ""; v = ""
      for (i = 4; i <= NF; i++) {
        split($i, kv, "=")
        if (kv[1] == "min") mn = kv[2]; else if (kv[1] == "max") mx = kv[2]
        else if (kv[1] == "default") df = kv[2]; else if (kv[1] == "value") v = kv[2]
      }
      if (v != "") print $1, mn, mx, (df == "" ? v : df), v
    }'
}
# The control that switches the camera's own white balance: its name changed in Linux 5.15.
capture_look_autowb() { awk '$1 == "white_balance_automatic" || $1 == "white_balance_temperature_auto" { print $1; exit }' <<< "$1"; }
# capture_look_pct <min> <max> <value> | capture_look_raw <min> <max> <percent>: between the two scales, rounded.
capture_look_pct() { awk -v a="$1" -v b="$2" -v v="$3" 'BEGIN { if (b <= a) { print 50; exit } printf "%d\n", (v - a) * 100 / (b - a) + 0.5 }'; }
capture_look_raw() { awk -v a="$1" -v b="$2" -v p="$3" 'BEGIN { printf "%d\n", a + (b - a) * p / 100 + (b >= a ? 0.5 : -0.5) }'; }
capture_look_saved() { [[ -r "$capture_look_file" ]] && sed -n "s/^$1[[:space:]]*=[[:space:]]*\"*\([a-z0-9]*\)\"*.*/\1/p" "$capture_look_file" | tail -n 1; }

# capture_look_json <device>: {"brightness": 0-100 or null, "warmth": 0-100, "auto" or null}, null where the
# camera has no such control.
capture_look_json() {
  local ctrls b w auto bj=null wj=null
  ctrls=$(capture_look_ctrls "$1")
  b=$(awk '$1 == "brightness"' <<< "$ctrls"); w=$(awk '$1 == "white_balance_temperature"' <<< "$ctrls")
  auto=$(capture_look_autowb "$ctrls")
  [[ -n "$b" ]] && { set -- $b; bj=$(capture_look_pct "$2" "$3" "$5"); }
  if [[ -n "$w" ]]; then
    set -- $w; wj=$(capture_look_pct "$2" "$3" "$5")
    [[ -n "$auto" && "$(awk -v n="$auto" '$1 == n { print $5 }' <<< "$ctrls")" == 1 ]] && wj='"auto"'
  fi
  printf '{"brightness":%s,"warmth":%s}\n' "$bj" "$wj"
}

# capture_look_set <device> <brightness|warmth> <0-100|auto>: on the camera now. 1 when it has no such control.
capture_look_set() {
  local d=$1 what=$2 to=$3 ctrls c auto
  ctrls=$(capture_look_ctrls "$d")
  case "$what" in
    brightness)
      c=$(awk '$1 == "brightness"' <<< "$ctrls"); [[ -n "$c" ]] || return 1
      set -- $c
      if [[ $to == auto ]]; then to=$4; else to=$(capture_look_raw "$2" "$3" "$to"); fi
      v4l2-ctl -d "$d" -c "brightness=$to" ;;
    warmth)
      c=$(awk '$1 == "white_balance_temperature"' <<< "$ctrls"); auto=$(capture_look_autowb "$ctrls")
      [[ -n "$c" ]] || return 1
      if [[ $to == auto ]]; then [[ -n "$auto" ]] || return 1; v4l2-ctl -d "$d" -c "$auto=1"; return; fi
      set -- $c
      # The temperature is taken only while the camera's own white balance is off.
      [[ -z "$auto" ]] || v4l2-ctl -d "$d" -c "$auto=0"
      v4l2-ctl -d "$d" -c "white_balance_temperature=$(capture_look_raw "$2" "$3" "$to")" ;;
    *) return 2 ;;
  esac
}

# capture_look_keep <brightness|warmth> <0-100|auto>: remembered for the next time the camera comes back.
capture_look_keep() {
  local tmp
  mkdir -p "${capture_look_file%/*}"
  tmp=$(mktemp "$capture_look_file.XXXXXX")
  { [[ -r "$capture_look_file" ]] && grep -v "^$1[[:space:]]*=" "$capture_look_file"
    if [[ $2 == auto ]]; then printf '%s = "auto"\n' "$1"; else printf '%s = %s\n' "$1" "$2"; fi; } > "$tmp" || true
  mv "$tmp" "$capture_look_file"
}

# capture_look_apply <device>: what was kept, put back on the camera.
capture_look_apply() {
  local k v
  for k in brightness warmth; do
    v=$(capture_look_saved "$k")
    [[ -n "$v" ]] && capture_look_set "$1" "$k" "$v" >/dev/null 2>&1 || true
  done
}
