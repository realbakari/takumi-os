#!/usr/bin/env bash
# Sound through PipeWire and WirePlumber, for commands/audio/* and the Palette's sound rows. Sourced,
# not run. See docs/sound.md. Everything is read from one pw-dump (the whole graph as JSON) and turned
# into two tables of JSON lines, devices and streams; changes go through wpctl, a stream is moved with
# pw-metadata, and media players are reached through playerctl. Runs on bash 3.2 (the tests feed
# hand-written dumps to fake tools on macOS).

# Takumi's own sound files sit beside this library: /usr/share/takumi/default when installed, the
# checkout's default/ otherwise. What a person chose lives in their home; what the computer keeps (the
# speaker tuning its hardware calls for) in /var/lib/takumi/audio.
audio_default="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." 2>/dev/null && pwd || true)/default"
audio_config="$HOME/.config/takumi/sound.toml"
audio_machine="${TAKUMI_AUDIO_STATE:-/var/lib/takumi/audio}"
audio_run="${XDG_RUNTIME_DIR:-$HOME/.local/state/takumi}"
audio_player_file="$HOME/.local/state/takumi/player"
audio_quality_file="$HOME/.config/pipewire/pipewire.conf.d/60-takumi-quality.conf"

# What Takumi calls a device or a codec's sound, each by its English, as one JSON object in the person's language;
# in English there is nothing to say. A device's own name stays its own.
declare -F words >/dev/null || . "$(dirname "${BASH_SOURCE[0]}")/words.sh"
audio_said() {
  if [[ -z "$(words_language)" ]]; then echo '{}'; return; fi
  {
    echo "Speakers"; words "Speakers"
    echo "Speaker"; words "Speaker"
    echo "Headphones"; words "Headphones"
    echo "Headset"; words "Headset"
    echo "Earbuds"; words "Earbuds"
    echo "Line out"; words "Line out"
    echo "Line in"; words "Line in"
    echo "Microphone"; words "Microphone"
    echo "Built-in microphone"; words "Built-in microphone"
    echo "Headset microphone"; words "Headset microphone"
    echo "An app"; words "An app"
    echo "standard quality"; words "standard quality"
    echo "good quality"; words "good quality"
    echo "good quality, short delay"; words "good quality, short delay"
    echo "high quality"; words "high quality"
    echo "very high quality"; words "very high quality"
    echo "basic quality, short delay"; words "basic quality, short delay"
    echo "call quality"; words "call quality"
    echo "phone-call quality"; words "phone-call quality"
    echo "{codec}, while an app uses the microphone"; words "{codec}, while an app uses the microphone"
  } | jq -Rnc '[inputs] | [range(0; length; 2) as $i | {key: .[$i], value: .[$i + 1]}] | from_entries'
}

# The whole graph. Fails when PipeWire is not running.
audio_dump() { pw-dump 2>/dev/null; }

# jq definitions the readers share. A node's property; a volume as a person reads it (PipeWire keeps
# volumes cubed, wpctl shows the cube root); the plain name of an output or input: from its device's
# active route when the route says what it is, the device's own name when the route is generic ("Analog
# Output" on a USB headset), and the raw description when nothing fits; and a Bluetooth codec in words.
audio_jq='
  def prop($k): (.info.props // {})[$k];
  def truthy: . == true or . == "true";
  def percent: (.channelVolumes // [1]) | max | pow(.; 1 / 3) * 100 | round;
  def names: [["out", "speaker", "Speakers"], ["out", "headphone", "Headphones"], ["out", "hdmi", "HDMI"],
              ["out", "line ?out", "Line out"], ["in", "internal|digital|dmic", "Built-in microphone"],
              ["in", "headset", "Headset microphone"], ["in", "line ?in", "Line in"], ["in", "mic", "Microphone"]];
  def plain($dir; $api; $route; $desc; $dev):
    if $api == "bluez5" then "Bluetooth: " + $desc
    elif $route == null then $desc
    else ((($route.name // "") + " " + ($route.description // "")) | ascii_downcase) as $r
      | (first(names[] | . as $n | select($n[0] == $dir and ($r | test($n[1]))) | $n[2]) // null) as $hit
      | if $hit == "HDMI" then "HDMI" + (($route.description // "") | [scan("[0-9]+$")] | if length > 0 then " " + .[0] else "" end)
        elif $hit != null then $hit
        elif (($route.description // "") | ascii_downcase | test("^(analog |digital )?(output|input)$")) then ($dev // $desc)
        else ($route.description // $desc) end
    end;
  def glyph($dir; $plain):
    if $dir == "in" then "mic" elif ($plain | startswith("Bluetooth")) then "bt"
    elif $plain == "Headphones" then "headphones" elif ($plain | startswith("HDMI")) then "display" else "vol" end;
  def codec_words($c; $profile):
    ({sbc: ["SBC", "standard quality"], sbc_xq: ["SBC XQ", "good quality"], aac: ["AAC", "good quality"],
      aac_eld: ["AAC-ELD", "good quality, short delay"], aptx: ["aptX", "high quality"], aptx_hd: ["aptX HD", "very high quality"],
      aptx_ll: ["aptX Low Latency", "good quality, short delay"], aptx_ll_duplex: ["aptX Low Latency", "good quality, short delay"],
      ldac: ["LDAC", "very high quality"], lc3plus_hr: ["LC3plus", "very high quality"], lc3: ["LC3", "high quality"],
      opus_05: ["Opus", "high quality"], opus_05_51: ["Opus", "high quality"], opus_05_71: ["Opus", "high quality"],
      opus_05_duplex: ["Opus", "high quality"], opus_05_pro: ["Opus", "very high quality"], opus_g: ["Opus", "good quality"],
      faststream: ["FastStream", "basic quality, short delay"], faststream_duplex: ["FastStream", "basic quality, short delay"],
      msbc: ["mSBC", "call quality"], cvsd: ["CVSD", "phone-call quality"], lc3_swb: ["LC3", "call quality"],
      g722: ["G.722", "call quality"]}[$c] // [($c | ascii_upcase), ""]) as $w
    | ($w[0] + (if $w[1] != "" then " · " + ($said[$w[1]] // $w[1]) else "" end)) as $codec
    | if ($profile // "" | test("headset|hfp|hsp")) then "{codec}, while an app uses the microphone" as $k | ($said[$k] // $k) | split("{codec}") | join($codec) else $codec end;
'

# Outputs and inputs, one JSON line each, from a dump on stdin: outputs first, the one in use first among
# them, then by PipeWire priority. The sink PipeWire makes up when there is no device (auto_null) is not an
# output a person can pick, and neither is a smart filter (the speaker tuning sits in front of the speakers
# and is never chosen by itself), so both are left out. Neither is a jack with nothing in it: a node whose
# route the card reports as unplugged (available "no", a headset microphone with no headset) is left out,
# unless it is the one in use. A Bluetooth device says how its sound travels.
# "plain" is in the person's language, "called" is the same in English, so either finds it.
#   {dir, id, serial, name, description, plain, called, short, glyph, default, priority, percent, muted, route,
#    bluetooth, address, codec, codecWords}
audio_devices() {
  jq -c --argjson said "$(audio_said)" "$audio_jq"'
    ([.[] | select(.type == "PipeWire:Interface:Metadata" and .props["metadata.name"] == "default")
          | .metadata[]? | select(.key == "default.audio.sink" or .key == "default.audio.source") | {(.key): .value.name}] | add // {}) as $def
    | (map(select(.type == "PipeWire:Interface:Device")
           | {key: (.id | tostring), value: {api: prop("device.api"), desc: prop("device.description"), routes: (.info.params.Route // []),
                 address: (prop("api.bluez5.address") // prop("device.string"))}}) | from_entries) as $devs
    | [ .[] | select(.type == "PipeWire:Interface:Node" and prop("node.name") != "auto_null" and prop("node.name") != "takumi-recording" and ((prop("filter.smart") | truthy) | not))
        | (prop("media.class") // "") as $class
        | (if ($class | startswith("Audio/Sink")) then "out" elif ($class | startswith("Audio/Source")) then "in" else empty end) as $dir
        | ($devs[(prop("device.id") // "" | tostring)] // null) as $d
        | (prop("card.profile.device") | tostring) as $pd
        | ((($d.routes // []) | map(select(.direction == (if $dir == "out" then "Output" else "Input" end) and (.device | tostring) == $pd)) | first) // null) as $route
        | (prop("node.description") // prop("node.name")) as $desc
        | (if (prop("node.name") // "" | startswith("bluez_")) then "bluez5" else (prop("device.api") // $d.api) end) as $api
        | select($route == null or ($route.available // "unknown") != "no"
                 or prop("node.name") == $def[if $dir == "out" then "default.audio.sink" else "default.audio.source" end])
        | plain($dir; $api; $route; $desc; $d.desc) as $called | ($said[$called] // $called) as $plain
        | (first(.info.params.Props[]? | select(has("channelVolumes"))) // {}) as $p
        | (prop("api.bluez5.codec") // "") as $codec
        | {dir: $dir, id: .id, serial: (prop("object.serial") // .id), name: prop("node.name"), description: $desc, plain: $plain, called: $called,
           short: ($plain | sub("^Bluetooth: "; "")), glyph: glyph($dir; $called),
           default: (prop("node.name") == $def[if $dir == "out" then "default.audio.sink" else "default.audio.source" end]),
           priority: (prop("priority.session") // 0 | tonumber? // 0), percent: ($p | percent), muted: ($p.mute == true),
           route: ($route.name // ""), bluetooth: ($api == "bluez5"), codec: $codec,
           address: (if $api == "bluez5" then
                       first((prop("api.bluez5.address"), $d.address, ((prop("node.name") // "") | split(".")[1]))
                             | strings | gsub("_"; ":") | select(test("^([0-9a-fA-F]{2}:){5}[0-9a-fA-F]{2}$"))) // ""
                     else "" end),
           codecWords: (if $codec == "" then "" else codec_words($codec; prop("api.bluez5.profile")) end)} ]
    | sort_by([(if .dir == "out" then 0 else 1 end), (if .default then 0 else 1 end), -.priority, .plain]) | .[]'
}

# What apps play and record, one JSON line each, from a dump on stdin. A stream that records a sink
# (a screen recorder taking the desktop sound) is not a microphone in use: monitor says so. The streams a
# filter runs inside the sound server (the speaker tuning, a headset's microphone bridge) share a link
# group and belong to no app, so they are left out.
#   {dir, id, serial, app, what, percent, muted, running, monitor}
audio_streams() {
  jq -c --argjson said "$(audio_said)" "$audio_jq"'
    .[] | select(.type == "PipeWire:Interface:Node" and prop("node.link-group") == null)
    | (prop("media.class") // "") as $class
    | (if $class == "Stream/Output/Audio" then "out" elif $class == "Stream/Input/Audio" then "in" else empty end) as $dir
    | (first(.info.params.Props[]? | select(has("channelVolumes"))) // {}) as $p
    | {dir: $dir, id: .id, serial: (prop("object.serial") // .id), app: (prop("application.name") // prop("node.name") // $said["An app"] // "An app"), what: (prop("media.name") // ""),
       percent: ($p | percent), muted: ($p.mute == true), running: (.info.state == "running"),
       monitor: (prop("stream.capture.sink") | truthy)}'
}

# audio_hearing: the apps hearing the microphone right now, one name a line, each once: a recording stream that is
# running, not muted and not a recording of the desktop sound, while the microphone itself is on. Nothing when the
# microphone is off or nothing records. Muting the sound says so (takumi audio volume mute): the sound off is not
# the microphone off, and a call still hears you.
audio_hearing() {
  local mic
  mic=$(audio_level source) || return 0
  [[ "${mic#* }" == no ]] || return 0
  audio_dump | audio_streams | jq -r 'select(.dir == "in" and .running and (.muted | not) and (.monitor | not)) | .app' | awk '!seen[$0]++'
}

# The device line for <out|in> <id|name>: the PipeWire id, the node name, or the plain name or description
# in any case; failing those, the first plain name that starts with it ("hdmi" finds "HDMI 1"). Device
# lines on stdin; prints nothing when none matches.
audio_find() {
  jq -cn --arg d "$1" --arg q "$2" '[inputs | select(.dir == $d)] as $all | ($q | ascii_downcase) as $l
    | (first($all[] | select((.id | tostring) == $q or .name == $q or any(.plain, .called, .short, .description; ascii_downcase == $l)))
       // first($all[] | select(any(.plain, .called; ascii_downcase | startswith($l))))) // empty'
}

# Say why, in words, where the person is (a notice in the Core, the line at a terminal), and exit.
audio_fail() {
  local said
  words_as_is said "$2"
  takumi notice mute "$said" >/dev/null 2>&1 || true
  printf '%s\n' "$said"; exit "$1"
}

# A Bluetooth connection can wait several seconds for its output. Number it
# before waiting, but supersede older requests only after a successful switch.
# Hold the lock across the default change and stream moves, never during sleep.
audio_output_route() {
  local order="$audio_run/takumi-output" issued applied
  mkdir -p "$order" || return 1
  {
    if command -v flock >/dev/null; then flock -w 3 8 || return 1; fi
    if [[ ! -s "$order/requests" ]] || ! read -r issued applied < "$order/requests" ||
       [[ ! $issued =~ ^[0-9]+$ || ! $applied =~ ^[0-9]+$ ]]; then
      issued=0; applied=0
    fi
    case "$1" in
      reserve)
        issued=$((issued + 1))
        printf '%s\n' "$issued" ;;
      manual)
        if [[ $2 == next ]]; then audio_next out; else audio_switch out "$2" "${3:-}"; fi
        # A manual switch finishes every outstanding wait. With no waiters,
        # switching and undoing it must leave the order file untouched.
        (( applied < issued )) || return 0
        applied=$issued ;;
      *)
        (( $1 > applied )) || return 0
        audio_move out "$2" "$3" quiet || return 1
        applied=$1 ;;
    esac
    printf '%s %s\n' "$issued" "$applied" > "$order/requests"
  } 8< "$order"
}

# audio_move <out|in> <device line> <dump> [quiet]: make it the default and move every stream of that kind to it.
# The streams are pinned with pw-metadata rather than left to follow the default, so a stream that an app
# or another tool pointed elsewhere moves too. A recording of the desktop sound stays where it is.
audio_move() {
  local dir=$1 dev=$2 dump=$3 id serial plain s
  IFS=$'\t' read -r id serial plain <<< "$(jq -r '[.id, .serial, .plain] | @tsv' <<< "$dev")"
  if declare -F undo_note >/dev/null; then   # the way back: the one in use now (lib/undo.sh)
    s=$(audio_devices <<< "$dump" | jq -r --arg d "$dir" 'select(.dir == $d and .default) | .plain' | head -n 1)
    [[ -z "$s" || "$s" == "$plain" ]] || undo_note audio "$(if [[ $dir == out ]]; then echo output; else echo input; fi)" "$s"
  fi
  if ! wpctl set-default "$id" >/dev/null 2>&1; then
    [[ ${4:-} != quiet ]] || return 1   # still connecting, try again with a fresh graph
    audio_fail 1 "$(words "Could not switch to {name}" name="$plain")"
  fi
  while IFS= read -r s; do
    if [[ -n "$s" ]]; then pw-metadata "$s" target.object "$serial" >/dev/null 2>&1 || true; fi
  done <<< "$(audio_streams <<< "$dump" | jq -r --arg d "$dir" 'select(.dir == $d and (.monitor | not)) | .id')"
}

# audio_switch <out|in> <id|name> [serial]: send sound to an output, or use a microphone, by name. Exit 1 sound is
# not running, 3 no such device.
audio_switch() {
  local dir=$1 q=$2 dump dev plain glyph
  dump=$(audio_dump) || audio_fail 1 "Sound is not running"
  dev=$(audio_devices <<< "$dump" | audio_find "$dir" "$q")
  if [[ -z "$dev" ]]; then
    [[ $dir == out ]] && audio_fail 3 "$(words "There is no output called {name}" name="$q")"
    audio_fail 3 "$(words "There is no microphone called {name}" name="$q")"
  fi
  # PipeWire can reuse an id between drawing a row and clicking it.
  if [[ -n "${3:-}" && "$(jq -r .serial <<< "$dev")" != "$3" ]]; then
    audio_fail 3 "That sound device has changed. Choose it again."
  fi
  audio_move "$dir" "$dev" "$dump"
  IFS=$'\t' read -r plain glyph <<< "$(jq -r '[.plain, .glyph] | @tsv' <<< "$dev")"
  if [[ $dir == out ]]; then
    takumi notice "$glyph" "$plain" "Sound goes here" >/dev/null 2>&1 || true
    words "Sound goes to {name}" name="$plain"
  else
    takumi notice mic "$plain" "Your microphone" >/dev/null 2>&1 || true
    words "{name} is now your microphone" name="$plain"
  fi
}

# audio_next <out|in>: the next output or microphone, in a fixed order (by priority, then by name), so the
# key goes round them all. The Core names it: "Sound: AirPods Pro", with its volume. Exit 1 sound is not
# running, 3 there is none.
audio_next() {
  local dir=$1 dump dev glyph short pct muted
  dump=$(audio_dump) || audio_fail 1 "Sound is not running"
  dev=$(audio_devices <<< "$dump" | jq -sc --arg d "$dir" '[.[] | select(.dir == $d)] | sort_by([-.priority, .plain, .name, .id]) as $all
    | ($all | length) as $n | ([$all[].default] | index(true)) as $i
    | if $n == 0 then empty else $all[(($i // -1) + 1) % $n] end')
  if [[ -z "$dev" ]]; then
    [[ $dir == out ]] && audio_fail 3 "There is no output"
    audio_fail 3 "There is no microphone"
  fi
  audio_move "$dir" "$dev" "$dump"
  IFS=$'\t' read -r glyph short pct muted <<< "$(jq -r '[.glyph, .short, .percent, .muted] | @tsv' <<< "$dev")"
  if [[ $dir == out ]]; then
    words -v short "Sound: {name}" name="$short"
    takumi notice "$glyph" "$short" "$([[ $muted == true ]] && words "muted" || true)" "$pct" >/dev/null 2>&1 || true
  else
    words -v short "Microphone: {name}" name="$short"
    takumi notice mic "$short" >/dev/null 2>&1 || true
  fi
  echo "$short"
}

# audio_level <sink|source>: "<0-100> <muted yes|no>" for the output or microphone in use, from wpctl,
# which answers faster than a whole dump (the volume keys repeat). Fails when there is none.
audio_level() {
  local target=@DEFAULT_AUDIO_SINK@ v
  [[ $1 == source ]] && target=@DEFAULT_AUDIO_SOURCE@
  v=$(LC_ALL=C wpctl get-volume "$target" 2>/dev/null) || return 1
  # A device can vanish during a switch. An incomplete reply is not a
  # successful read of zero volume or an indication that mute is off.
  local volume='^Volume:[[:blank:]]+[0-9]+([.][0-9]+)?([[:blank:]]+\[MUTED\])?[[:blank:]]*$'
  [[ "$v" =~ $volume ]] || return 1
  LC_ALL=C awk '{ printf "%d %s\n", $2 * 100 + 0.5, ($3 == "[MUTED]" ? "yes" : "no") }' <<< "$v"
}

# audio_set_app <stream id> <0-100|mute|unmute> [serial]: one app's own volume. Setting a level also unmutes, so
# a person who asks for 50% hears it. Exit 1 sound is not running, 2 not a level, 3 no such stream.
audio_set_app() {
  local id=$1 level=$2 dump line app pct
  case "$level" in
    mute | unmute) ;;
    *) [[ "$level" =~ ^[0-9]+$ && "$level" -le 100 ]] || { echo "usage: takumi audio app <stream id> <0-100|mute|unmute>" >&2; exit 2; } ;;
  esac
  dump=$(audio_dump) || audio_fail 1 "Sound is not running"
  line=$(audio_streams <<< "$dump" | jq -cn --arg id "$id" 'first(inputs | select((.id | tostring) == $id))')
  [[ -n "$line" ]] || audio_fail 3 "$(words "No app is playing with the number {n}" n="$id")"
  if [[ -n "${3:-}" && "$(jq -r .serial <<< "$line")" != "$3" ]]; then
    audio_fail 3 "That audio stream has changed. Choose it again."
  fi
  IFS=$'\t' read -r app pct <<< "$(jq -r '[.app, .percent] | @tsv' <<< "$line")"
  case "$level" in
    mute)
      wpctl set-mute "$id" 1 >/dev/null 2>&1 || audio_fail 1 "$(words "Could not mute {name}" name="$app")"
      takumi notice mute "$app" "Muted" 0 >/dev/null 2>&1 || true; words "{app} is muted" app="$app" ;;
    unmute)
      wpctl set-mute "$id" 0 >/dev/null 2>&1 || audio_fail 1 "$(words "Could not unmute {name}" name="$app")"
      takumi notice vol "$app" "" "$pct" >/dev/null 2>&1 || true; words "{app} is back on at {n}%" app="$app" n="$pct" ;;
    *)
      { wpctl set-volume -l 1.0 "$id" "$level%" && wpctl set-mute "$id" 0; } >/dev/null 2>&1 || audio_fail 1 "$(words "Could not set {name} to {n}%" name="$app" n="$level")"
      takumi notice vol "$app" "" "$level" >/dev/null 2>&1 || true; words "{app} at {n}%" app="$app" n="$level" ;;
  esac
}

# The players the media keys can reach, as the Audio Deck shows them: [{name, status, title, artist}]. An empty
# list without playerctl or with nothing open.
audio_deck_players() {
  command -v playerctl >/dev/null || { echo '[]'; return 0; }
  { playerctl -a metadata --format '{{playerName}}'$'\t''{{status}}'$'\t''{{title}}'$'\t''{{artist}}' 2>/dev/null || true; } \
    | jq -Rsc 'split("\n") | map(select(length > 0) | split("\t") | {name: .[0], status: (.[1] // ""), title: (.[2] // ""), artist: (.[3] // "")})'
}

# What the Audio Deck window draws, as one JSON line: every output and input a person can pick, each app that
# plays with the output it is linked to (`to`, an output's id, or null when it goes through a filter), each app
# that listens with the microphone it takes (`from`), and the players. A stream that only watches an output
# (the Deck's own level reader, a screen recording's sound) is not listening to anyone, so it is left out.
#   {at, running, outputs[], inputs[], playing[], listening[], players[]}
audio_deck() {
  local dump devices streams links
  dump=$(audio_dump) || dump=""
  if [[ -z "$dump" ]]; then
    printf '{"at":%s,"running":false,"outputs":[],"inputs":[],"playing":[],"listening":[],"players":[]}\n' "${TAKUMI_NOW:-$(date +%s)}"
    return 0
  fi
  devices=$(audio_devices <<< "$dump" | jq -sc .)
  streams=$(audio_streams <<< "$dump" | jq -sc .)
  links=$(jq -c '[.[] | select(.type == "PipeWire:Interface:Link") | [.info["output-node-id"], .info["input-node-id"]]] | unique' <<< "$dump")
  jq -cn --argjson d "$devices" --argjson s "$streams" --argjson l "$links" --argjson p "$(audio_deck_players)" --argjson at "${TAKUMI_NOW:-$(date +%s)}" '
    [$d[] | select(.dir == "out")] as $outs | [$d[] | select(.dir == "in")] as $ins
    | {at: $at, running: true, outputs: $outs, inputs: $ins,
       playing: [$s[] | select(.dir == "out") | . as $x
                 | . + {to: (first($l[] | select(.[0] == $x.id) | .[1] as $n | $outs[] | select(.id == $n) | .id) // null)}],
       listening: [$s[] | select(.dir == "in" and (.monitor | not)) | . as $x
                   | . + {from: (first($l[] | select(.[1] == $x.id) | .[0] as $n | $ins[] | select(.id == $n) | .id) // null)}],
       players: $p}'
}

# The output as it sounds now, a line twenty times a second for as long as it is read: "<peak> <level>", each
# from 0 (silence) to 1 (full scale), the level being the root mean square. It listens to the output in use
# after its volume (pw-record with stream.capture.sink, the way PipeWire documents watching a sink: pw-cat(1)),
# at 8000 samples a second in one channel, which is plenty for a level. It hears no microphone, and marked as
# watching an output it does not light the microphone mark. With "mic", the Deck's Test the microphone, it hears
# the microphone in use instead, as any recording does, so the microphone mark lights while it lasts. Exit 1
# without pw-record.
audio_levels() {
  command -v pw-record >/dev/null && command -v od >/dev/null || return 1
  local buf=() props='{ stream.capture.sink = true, node.name = "takumi-deck-level", media.name = "Audio Deck level" }'
  [[ "${1:-}" == mic ]] && props='{ node.name = "takumi-deck-mic", application.name = "Audio Deck", media.name = "Audio Deck microphone test" }'
  command -v stdbuf >/dev/null && buf=(stdbuf -oL)
  pw-record -P "$props" \
      --format s16 --rate 8000 --channels 1 --raw - 2>/dev/null \
    | ${buf[@]+"${buf[@]}"} od -An -v -td2 -w800 \
    | awk '{ p = 0; s = 0
             for (i = 1; i <= NF; i++) { v = $i < 0 ? -$i : $i; if (v > p) p = v; s += $i * $i }
             printf "%.4f %.4f\n", p / 32768, sqrt(s / (NF ? NF : 1)) / 32768; fflush() }'
}

# One line for the resting Core: <volume 0-100> <muted yes|no> <output name> <mic in use yes|no>. The
# output name can hold spaces, so a reader takes the first two words and the last, and the name is what
# is between. With no output, or no PipeWire, the volume is -1 and the name is "No output".
audio_state() {
  local dump devices streams out mic
  if dump=$(audio_dump); then
    devices=$(audio_devices <<< "$dump"); streams=$(audio_streams <<< "$dump")
    out=$(jq -rn 'first(inputs | select(.dir == "out" and .default)) | "\(.percent) \(if .muted then "yes" else "no" end) \(.plain)"' <<< "$devices")
    mic=$(jq -rn '[inputs | select(.dir == "in" and .running and (.monitor | not))] | if length > 0 then "yes" else "no" end' <<< "$streams")
  fi
  printf '%s %s\n' "${out:--1 no No output}" "${mic:-no}"
}

# --marks keeps the first three fields. --privacy also reports screen capture,
# unclassified video and our own recorder's camera mode (no, yes or film).
audio_marks() {
  local dump marker pid camera=no sound=none key value
  marker="${XDG_RUNTIME_DIR:-$HOME/.local/state/takumi}/takumi-recording"
  # Direct capture may bypass PipeWire. Ignore a dead recorder's leftover files.
  if [[ -r "$marker" && -r "$marker.parts" ]] && read -r pid _ < "$marker" &&
      [[ "$pid" =~ ^[1-9][0-9]*$ ]] && kill -0 "$pid" 2>/dev/null; then
    while read -r key value; do
      case "$key:$value" in
        camera:film|camera:yes) camera=$value ;;
        sound:mic|sound:both) sound=$value ;;
      esac
    done < "$marker.parts"
  fi
  dump=$(audio_dump) || dump='[]'
  jq -r --argjson said '{}' --arg camera "$camera" --arg sound "$sound" --arg mode "${1:-}" "$audio_jq"'
    def kind:
      if prop("media.role") == "Screen" then "screen"
      elif prop("media.role") == "Camera" or prop("device.api") == "v4l2" or prop("device.api") == "libcamera"
        or prop("api.v4l2.path") != null then "camera"
      else null end;
    ([.[] | select(.type == "PipeWire:Interface:Metadata" and .props["metadata.name"] == "default") | .metadata[]?
       | select(.key == "default.audio.source") | .value.name] | first) as $source
    | [.[] | select(.type == "PipeWire:Interface:Node")] as $nodes
    | [$nodes[] | select(.info.state == "running")] as $on
    | [.[] | select(.type == "PipeWire:Interface:Link" and .info.state == "active") | .info] as $links
    | [$on[] | select(prop("media.class") == "Stream/Input/Video") as $stream
       | ([$links[] | select(.["input-node-id"] == $stream.id) | .["output-node-id"]]) as $inputs
       | ([$on[] | select(.id as $id | $inputs | index($id)) | kind | select(. != null)]) as $sources
       | if ($sources | length) > 0 then $sources[] else ($stream | kind) // "unknown" end] as $video
    | [($sound != "none" or any($on[]; prop("media.class") == "Stream/Input/Audio" and prop("node.link-group") == null and ((prop("stream.capture.sink") | truthy) | not))),
       ($camera != "no" or any($video[]; . == "camera")),
       any($nodes[]; $source != null and prop("node.name") == $source and ((first(.info.params.Props[]? | select(has("mute"))) // {}) | .mute == true)),
       any($video[]; . == "screen"), any($video[]; . == "unknown")]
    | map(if . then "yes" else "no" end)
    # --privacy adds the recorder'"'"'s camera and, last, the name of the app that is capturing (its words may
    # hold spaces, so it is the rest of the line), for the Core'"'"'s privacy mark.
    | ([$on[] | select(prop("media.class") == "Stream/Input/Audio" or prop("media.class") == "Stream/Input/Video")
        | (prop("application.name") // prop("node.name") // empty) | tostring | gsub("[\\n\\t|]"; " ")] | first // "") as $who
    | if $mode == "--privacy" then . + [$camera] + (if $who != "" then [$who] else [] end) else .[:3] end | join(" ")' <<< "${dump:-[]}"
}

# Media players (MPRIS), through playerctl. The one the media keys control is remembered by name in
# ~/.local/state/takumi/player; while it is closed the keys reach another of its kind (a new Firefox window
# is still Firefox), then whichever player is open.
audio_players() { playerctl -l 2>/dev/null | awk 'NF && !seen[$0]++' || true; }
audio_player_chosen() {
  local p=""
  if [[ -r "$audio_player_file" ]]; then IFS= read -r p < "$audio_player_file" || true; fi
  printf '%s' "$p"
}
# A player's kind: "firefox.instance_1_23" is firefox; a name without an instance is its own kind.
audio_player_kind() { printf '%s' "${1%%.instance*}"; }
# The players the keys try, in order, for playerctl --player.
audio_player_targets() {
  local p kind; p=$(audio_player_chosen); kind=$(audio_player_kind "$p")
  if [[ -z "$p" ]]; then echo "%any"
  elif [[ "$kind" != "$p" ]]; then echo "$p,$kind,%any"
  else echo "$p,%any"; fi
}
# A player's name as a person reads it.
audio_player_name() {
  local k lower; k=$(audio_player_kind "$1"); k=${k##*.}
  lower=$(printf '%s' "$k" | tr '[:upper:]' '[:lower:]')
  case "$lower" in
    firefox) echo Firefox ;; chromium) echo Chromium ;; chrome | google-chrome) echo Chrome ;; brave | brave-browser) echo Brave ;;
    spotify) echo Spotify ;; vlc) echo VLC ;; mpv) echo mpv ;; celluloid) echo Celluloid ;; showtime | totem) echo Videos ;;
    rhythmbox) echo Rhythmbox ;; *) printf '%s%s\n' "$(printf '%s' "${k:0:1}" | tr '[:lower:]' '[:upper:]')" "${k:1}" ;;
  esac
}
# The player the keys reach now: the chosen one, one of its kind, or the first open. Fails when none is open.
audio_player_now() {
  local chosen kind players p
  players=$(audio_players); [[ -n "$players" ]] || return 1
  chosen=$(audio_player_chosen); kind=$(audio_player_kind "$chosen")
  if [[ -n "$chosen" ]]; then
    while IFS= read -r p; do if [[ "$p" == "$chosen" ]]; then echo "$p"; return 0; fi; done <<< "$players"
    while IFS= read -r p; do if [[ "$(audio_player_kind "$p")" == "$kind" ]]; then echo "$p"; return 0; fi; done <<< "$players"
  fi
  head -n 1 <<< "$players"
}
# audio_player_choose <next|previous|name>: which player the media keys control, remembered; the Core names
# it. A name is playerctl's, its kind ("spotify") or the name a person reads ("Spotify"). Exit 3 when no
# player is open or none has that name.
audio_player_choose() {
  local want=$1 players now p n=0 at=-1 pick="" name track lower
  players=$(audio_players)
  [[ -n "$players" ]] || audio_fail 3 "No media app is open"
  case "$want" in
    next | previous)
      now=$(audio_player_now || true)
      while IFS= read -r p; do [[ "$p" == "$now" ]] && at=$n; n=$((n + 1)); done <<< "$players"
      if [[ $want == next ]]; then at=$(( (at + 1) % n )); else at=$(( (at - 1 + n) % n )); fi
      n=0; while IFS= read -r p; do [[ $n -eq $at ]] && pick=$p; n=$((n + 1)); done <<< "$players" ;;
    *)
      lower=$(printf '%s' "$want" | tr '[:upper:]' '[:lower:]')
      while IFS= read -r p; do
        if [[ -z "$pick" ]] && { [[ "$p" == "$want" ]] || [[ "$(audio_player_kind "$p")" == "$want" ]] ||
             [[ "$(audio_player_name "$p" | tr '[:upper:]' '[:lower:]')" == "$lower" ]]; }; then pick=$p; fi
      done <<< "$players"
      [[ -n "$pick" ]] || audio_fail 3 "$(words "No media app called {name} is open" name="$want")" ;;
  esac
  mkdir -p "$(dirname "$audio_player_file")"
  printf '%s\n' "$pick" > "$audio_player_file"
  name=$(audio_player_name "$pick")
  track=$(playerctl -p "$pick" metadata title 2>/dev/null || true)
  takumi notice play "$(words "Media keys: {name}" name="$name")" "$track" >/dev/null 2>&1 || true
  words "The media keys control {name}" name="$name"
}

# Sound quality: Balanced (one sample rate, a longer buffer: the least battery, never a crackle) or Studio
# (each song at its own rate, a short delay: for hi-res music, recording and instruments). The choice is a
# pipewire.conf.d file in the home, copied from default/pipewire/, and applied at once through PipeWire's
# settings metadata (each default.clock.<key> in the file is clock.<key> there), so nothing restarts.
audio_quality_now() {
  local q=""
  if [[ -f "$audio_quality_file" ]]; then q=$(sed -n '1s/^# takumi sound quality: //p' "$audio_quality_file"); fi
  case "$q" in studio) echo studio ;; *) echo balanced ;; esac
}
audio_quality_name() { if [[ $1 == studio ]]; then words "Studio quality"; else words "Balanced"; fi; }
audio_quality_set() {
  local src="$audio_default/pipewire/$1.conf" key val
  [[ -f "$src" ]] || audio_fail 1 "$(words "Takumi's sound settings are missing ({path})" path="$src")"
  mkdir -p "$(dirname "$audio_quality_file")"
  cp "$src" "$audio_quality_file.tmp" && mv "$audio_quality_file.tmp" "$audio_quality_file"
  while read -r key val; do
    if [[ -n "$key" ]]; then pw-metadata -n settings 0 "$key" "$val" >/dev/null 2>&1 || true; fi
  done <<< "$(sed -n 's/#.*//; s/^ *default\.\(clock\.[a-z-]*\) *= *\(.*[^ ]\) *$/\1 \2/p' "$src")"
}

# Speaker tunings: a filter graph (EQ and limiter) that PipeWire runs in front of the built-in speakers,
# as data in default/audio/tunings/<name>.conf (a person's own in ~/.config/takumi/tunings/ win). The
# computer's tuning, which its hardware data chooses, is a name in /var/lib/takumi/audio/tuning; a person's
# own choice in ~/.config/takumi/sound.toml wins over it.
audio_tuning_dirs() { printf '%s\n' "$HOME/.config/takumi/tunings" "$audio_default/audio/tunings"; }
# audio_tuning_file <name>: the tuning's file. Fails for a name that is not one.
audio_tuning_file() {
  local d
  [[ "$1" =~ ^[a-z0-9][a-z0-9-]*$ ]] || return 1
  while IFS= read -r d; do
    if [[ -f "$d/$1.conf" ]]; then printf '%s\n' "$d/$1.conf"; return 0; fi
  done <<< "$(audio_tuning_dirs)"
  return 1
}
# audio_tuning_meta <file> <title|about|needs>: a "# key: value" line from a tuning's head.
audio_tuning_meta() { awk -v k="# $2: " 'index($0, k) == 1 { print substr($0, length(k) + 1); exit }' "$1"; }
# Every tuning, one per line: name <tab> title.
audio_tuning_list() {
  local d f n seen=" "
  while IFS= read -r d; do
    for f in "$d"/*.conf; do
      [[ -f "$f" ]] || continue
      n=$(basename "$f" .conf)
      [[ "$n" =~ ^[a-z0-9][a-z0-9-]*$ && "$seen" != *" $n "* ]] || continue
      seen="$seen$n "
      printf '%s\t%s\n' "$n" "$(audio_tuning_meta "$f" title)"
    done
  done <<< "$(audio_tuning_dirs)"
}
# audio_setting <table> <key>: a value from sound.toml, or nothing.
audio_setting() {
  [[ -f "$audio_config" ]] || return 0
  awk -v t="[$1]" -v k="$2" '
    /^\[/ { inside = ($0 == t); next }
    inside && $1 == k && $2 == "=" { v = $0; sub(/^[^"]*"/, "", v); sub(/".*$/, "", v); print v; exit }' "$audio_config"
}
# audio_tuning_save <state on|off> <profile> <node> <route>: a person's choice, written whole. The node and its
# route are set only when a person tuned an output other than the built-in speakers.
audio_tuning_save() {
  mkdir -p "$(dirname "$audio_config")"
  {
    printf '# Sound, as set from the Core. See docs/sound.md.\n\n'
    printf '[tuning]\n'
    printf 'state = "%s"\n' "$1"
    printf 'profile = "%s"\n' "$2"
    printf 'node = "%s"\n' "$(printf '%s' "$3" | tr -d '"')"
    printf 'route = "%s"\n' "$(printf '%s' "$4" | tr -d '"')"
  } > "$audio_config.tmp"
  mv "$audio_config.tmp" "$audio_config"
}
# The tuning this computer's hardware calls for, or nothing.
audio_tuning_computer() {
  local p=""
  if [[ -r "$audio_machine/tuning" ]]; then IFS= read -r p < "$audio_machine/tuning" || true; fi
  if [[ "$p" =~ ^[a-z0-9][a-z0-9-]*$ ]]; then printf '%s\n' "$p"; fi
}
# The tuning that should run for this person, or nothing: their own choice, else the computer's.
audio_tuning_wanted() {
  local state profile
  state=$(audio_setting tuning state); profile=$(audio_setting tuning profile)
  case "$state" in
    off) return 0 ;;
    on) [[ -n "$profile" ]] || profile=$(audio_tuning_computer); printf '%s\n' "${profile:-laptop-speakers}" ;;
    *) audio_tuning_computer ;;
  esac
}
# audio_tuning_missing <file>: when a LADSPA plugin the tuning runs is not installed, the package it needs
# (the tuning's "# needs:" line, else the plugin's name), and true. An LV2 plugin is named by an address
# and is left to PipeWire to find.
audio_tuning_missing() {
  local p d found need
  while IFS= read -r p; do
    [[ -n "$p" && "$p" != *:* ]] || continue
    found=no
    while IFS= read -r d; do
      if [[ -n "$d" ]] && { [[ -f "$d/$p.so" ]] || [[ -f "$d/$p" ]]; }; then found=yes; fi
    done <<< "$(printf '%s\n' "${LADSPA_PATH:-/usr/lib/ladspa:/usr/lib64/ladspa}" | tr ':' '\n')"
    if [[ $found == no ]]; then
      need=$(audio_tuning_meta "$1" needs)
      if [[ -n "$need" ]]; then printf '%s\n' "${need%% *}"; else printf '%s\n' "$p"; fi
      return 0
    fi
  done <<< "$(sed -n 's/#.*//; s/^.*plugin *= *"\{0,1\}\([^" ]*\)"\{0,1\}.*$/\1/p' "$1")"
  return 1
}
# The built-in speakers, from a dump on stdin: {id, name, route} of the output whose device has a speaker
# route, whichever route is in use now (headphones may be plugged in), or nothing.
audio_speakers() {
  jq -c --argjson said '{}' "$audio_jq"'
    (map(select(.type == "PipeWire:Interface:Device")
         | {key: (.id | tostring), value: ((.info.params.EnumRoute // []) + (.info.params.Route // []))}) | from_entries) as $routes
    | first(.[] | select(.type == "PipeWire:Interface:Node" and ((prop("media.class") // "") | startswith("Audio/Sink"))
                         and ((prop("filter.smart") | truthy) | not))
            | (prop("card.profile.device") | tostring) as $pd
            | first(($routes[(prop("device.id") // "" | tostring)] // [])[]
                    | select(.direction == "Output" and (((.name // "") + " " + (.description // "")) | ascii_downcase | test("speaker"))
                             and ((.devices // [.device]) | map(tostring) | index($pd) != null))) as $r
            | {id: .id, name: prop("node.name"), route: $r.name}) // empty'
}
# audio_tuning_config <tuning file> <node name>: the PipeWire configuration the tuning runs as, a small
# PipeWire of its own (as PipeWire's filter-chain.conf runs filters) whose one filter is a WirePlumber smart
# filter in front of that node: whatever plays to the speakers goes through it, and it is never an output
# of its own. It starts disabled; takumi audio tuning run turns it on while the speakers' route is in use.
# https://docs.pipewire.org/page_module_filter_chain.html
# https://pipewire.pages.freedesktop.org/wireplumber/policies/smart_filters.html
audio_tuning_config() {
  printf '# Written by takumi audio tuning from %s, for %s, at each start. See docs/sound.md.\n' "$1" "$2"
  cat <<'HEAD'
context.properties = {
    log.level = 0
}
context.spa-libs = {
    audio.convert.* = audioconvert/libspa-audioconvert
    support.*       = support/libspa-support
}
context.modules = [
    { name = libpipewire-module-rt flags = [ ifexists nofail ] }
    { name = libpipewire-module-protocol-native }
    { name = libpipewire-module-client-node }
    { name = libpipewire-module-adapter }
    { name = libpipewire-module-filter-chain
        args = {
            node.description = "Speaker tuning"
            media.name       = "Speaker tuning"
HEAD
  sed 's/^/            /' "$1"
  cat <<TAIL
            audio.channels = 2
            audio.position = [ FL FR ]
            capture.props = {
                node.name             = "takumi_tuning"
                media.class           = Audio/Sink
                filter.smart          = true
                filter.smart.name     = "takumi-tuning"
                filter.smart.disabled = true
                filter.smart.target   = { node.name = "$2" }
            }
            playback.props = {
                node.name         = "takumi_tuning.out"
                node.passive      = true
                stream.dont-remix = true
            }
        }
    }
]
TAIL
}
# audio_tuning_follow <node name> <route> <tuning pid>: turn the tuning on while that node's route is in use
# (the speakers, not the headphones on the same jack) and off otherwise, as PipeWire reports each change:
# pw-dump -m prints the graph, then each change, as JSON. With no route, it stays on. Returns 1 when the
# tuning or PipeWire goes away. The filter's node id is kept in audio_tuning_fid for the clean-up.
audio_tuning_fid=""
audio_tuning_follow() {
  local node=$1 route=$2 pid=$3 line last="" seen=no rc engaged fid
  exec 3< <(pw-dump -m -N 2>/dev/null | jq -n --unbuffered -r --arg node "$node" --arg route "$route" '
    def keep($o):
      ($o.id | tostring) as $k
      | if $o.info == null then del(.nodes[$k]) | del(.routes[$k])
        elif $o.type == "PipeWire:Interface:Node" and $o.info.props != null then
          .nodes[$k] = {name: ($o.info.props["node.name"] // ""), device: ($o.info.props["device.id"] // "" | tostring),
                        pd: ($o.info.props["card.profile.device"] // "" | tostring), smart: ($o.info.props["filter.smart.name"] // "")}
        elif $o.type == "PipeWire:Interface:Device" and $o.info.params.Route != null then .routes[$k] = $o.info.params.Route
        else . end;
    foreach inputs as $batch ({nodes: {}, routes: {}}; reduce ($batch[]?) as $o (.; keep($o));
      ([.nodes[] | select(.name == $node)] | first) as $n
      | ([.nodes | to_entries[] | select(.value.smart == "takumi-tuning") | .key] | first // "0") as $f
      | (if $n == null then "no" elif $route == "" then "yes"
         elif ([(.routes[$n.device] // [])[] | select(.direction == "Output" and (.device | tostring) == $n.pd) | .name] | first) == $route then "yes"
         else "no" end) + " " + $f)')
  while :; do
    rc=0; IFS= read -r -t 2 line <&3 || rc=$?
    if (( rc > 128 )); then kill -0 "$pid" 2>/dev/null || return 1; continue; fi   # a quiet moment: is the tuning still there?
    (( rc == 0 )) || return 1                                                       # PipeWire went away
    engaged=${line%% *}; fid=${line##* }
    if [[ "$fid" == 0 ]]; then [[ $seen == no ]] || return 1; continue; fi        # its node went away
    seen=yes; audio_tuning_fid=$fid
    [[ "$line" != "$last" ]] || continue
    last=$line
    if [[ $engaged == yes ]]; then
      pw-metadata -n filters "$fid" filter.smart.disabled false Spa:String:JSON >/dev/null 2>&1 || true
    else
      pw-metadata -n filters "$fid" filter.smart.disabled true Spa:String:JSON >/dev/null 2>&1 || true
    fi
  done
}
# Start (or start again) the tuning for this session: Takumi's takumi-tuning.service when it is installed,
# else the same command as a unit of its own until the session ends.
audio_tuning_start() {
  local unit
  unit=$(systemctl --user cat takumi-tuning.service 2>/dev/null | sed -n 1p || true)
  systemctl --user stop takumi-tuning.service >/dev/null 2>&1 || true
  if [[ "$unit" == *"/systemd/user/takumi-tuning.service" ]]; then
    systemctl --user start takumi-tuning.service >/dev/null 2>&1
  else
    systemd-run --user --unit=takumi-tuning --collect --quiet takumi audio tuning run >/dev/null 2>&1
  fi
}
audio_tuning_stop() { systemctl --user stop takumi-tuning.service >/dev/null 2>&1 || true; }
# True while the tuning's filter is in the graph (a dump on stdin).
audio_tuning_running() { [[ "$(jq -r 'any(.[]; (.info.props // {})["node.name"] == "takumi_tuning")')" == true ]]; }
