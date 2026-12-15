# Radio: live stations from everywhere, from the open directory of Radio Browser
# (https://api.radio-browser.info/), played by mpv (https://mpv.io/manual/stable/). The directory is asked
# what you search for, or which stations are most listened to in the country this computer's time zone is
# in; asking sends those words, and the station you play, to one of its servers, and nothing about you. A
# station plays in mpv on its own, so it keeps playing with the window closed, shows in the Audio Deck as
# "Radio", and is asked what it is playing through mpv's own socket. See docs/radio.md.

radio_agent="Takumi-Radio/1"
radio_cache="${XDG_CACHE_HOME:-$HOME/.cache}/takumi/radio"
radio_room="${XDG_RUNTIME_DIR:-/tmp}/takumi/radio"
radio_kept="${XDG_CONFIG_HOME:-$HOME/.config}/takumi/radio/kept.jsonl"
radio_heard="${XDG_STATE_HOME:-$HOME/.local/state}/takumi/radio/heard.jsonl"
radio_zoneinfo=${TAKUMI_ZONEINFO:-/usr/share/zoneinfo}

# The directory's servers: the names behind all.api.radio-browser.info, as its documentation asks, in a new
# order each time (radio_ask asks the one that answered last before these). TAKUMI_RADIO_SERVER names one (the tests' fake).
radio_servers() {
  if [[ -n "${TAKUMI_RADIO_SERVER:-}" ]]; then printf '%s\n' "$TAKUMI_RADIO_SERVER"; return 0; fi
  local names ip
  names=$(getent ahostsv4 all.api.radio-browser.info 2>/dev/null | awk '{ print $1 }' | sort -u | while read -r ip; do
    getent hosts "$ip" 2>/dev/null | awk '{ print $2 }'
  done | grep -E '^[a-z0-9.-]+\.api\.radio-browser\.info$' || true)
  [[ -n "$names" ]] || names="de1.api.radio-browser.info"
  printf '%s\n' "$names" | awk 'BEGIN { srand() } { print rand() "\t" $0 }' | sort | cut -f2-
}

# radio_ask <path and query>: the directory's answer, JSON, from the first server that gives one.
radio_ask() {
  local s out last
  mkdir -p "$radio_cache"
  # The server that answered last is asked first, before any is looked up.
  last=$(cat "$radio_cache/server" 2>/dev/null || true)
  if [[ -z "${TAKUMI_RADIO_SERVER:-}" && "$last" =~ ^[a-z0-9.-]+\.api\.radio-browser\.info$ ]] &&
     out=$(curl -fsS --max-time 12 --proto '=https' -A "$radio_agent" "https://$last$1" 2>/dev/null); then
    printf '%s\n' "$out"; return 0
  fi
  while IFS= read -r s; do
    [[ -n "$s" ]] || continue
    if [[ "$s" == http* ]]; then out=$(curl -fsS --max-time 12 -A "$radio_agent" "$s$1" 2>/dev/null) || continue
    else out=$(curl -fsS --max-time 12 --proto '=https' -A "$radio_agent" "https://$s$1" 2>/dev/null) || continue; fi
    [[ "$s" == http* ]] || printf '%s\n' "$s" > "$radio_cache/server"
    printf '%s\n' "$out"
    return 0
  done < <(radio_servers | grep -vxF -- "${last:-.}")
  return 1
}

# The directory's stations, read into Takumi's: {id, name, url, home, place, cc, lat, lon, placed, codec,
# bitrate, tags, votes, listeners}. listeners is how many times it was played in the last day.
radio_countries() {
  local f
  for f in "${TAKUMI_COUNTRIES:-}" "$(dirname "${BASH_SOURCE[0]}")/../default/connections/countries.tsv" /usr/share/takumi/default/connections/countries.tsv; do
    [[ -n "$f" && -f "$f" ]] && { jq -Rsc 'split("\n") | map(select(length > 0 and (startswith("#") | not)) | split("\t") | {key: .[0], value: {lat: (.[1] | tonumber), lon: (.[2] | tonumber)}}) | from_entries' "$f"; return 0; }
  done
  echo '{}'
}

# A station that gives no place of its own is put at the middle of its country, from the table Connections
# uses, and marked placed: "country"; one that gives its own is placed: "own".
radio_shape() {
  jq -c --argjson cc "$(radio_countries)" '[.[] | select(.lastcheckok == 1 or .lastcheckok == null) | select((.url_resolved // .url // "") | test("^https?://"))
          | {id: .stationuuid, name: (.name | gsub("^\\s+|\\s+$"; "")), url: (.url_resolved // .url), home: (.homepage // ""),
             place: ([.state, .country] | map(select(. != null and . != "")) | join(", ")), cc: (.countrycode // ""),
             lat: (if .geo_lat == null then null else .geo_lat end), lon: (if .geo_long == null then null else .geo_long end),
             codec: (.codec // ""), bitrate: (.bitrate // 0), tags: ((.tags // "") | split(",") | map(select(. != "")) | .[:4]),
             votes: (.votes // 0), listeners: (.clickcount // 0)}]
         | unique_by(.id) | sort_by(-.listeners)
         | map(if .lat != null and .lon != null then . + {placed: "own"}
               elif $cc[.cc] then . + {lat: $cc[.cc].lat, lon: $cc[.cc].lon, placed: "country"}
               else . + {placed: "none"} end)'
}

# A list, kept an hour so the window and a second look ask nothing: $1 a name for it, $2 the question.
radio_list() {
  local file="$radio_cache/list-$1.json"
  mkdir -p "$radio_cache"
  if [[ -s "$file" && -z "$(find "$file" -mmin +60 2>/dev/null)" && -z "${TAKUMI_RADIO_FRESH:-}" ]]; then cat "$file"; return 0; fi
  local raw
  raw=$(radio_ask "$2") || { [[ -s "$file" ]] && { cat "$file"; return 0; }; return 1; }
  radio_shape <<< "$raw" > "$file.part" && mv "$file.part" "$file"
  cat "$file"
}

# The country this computer's time zone is in, as its two letters; nothing when it is not known.
radio_country() {
  local z
  z=$(timedatectl show -p Timezone --value 2>/dev/null || true)
  [[ -n "$z" ]] || z=$(readlink /etc/localtime 2>/dev/null | sed -n 's|.*/zoneinfo/||p' || true)
  [[ -n "$z" && -f "$radio_zoneinfo/zone.tab" ]] || return 0
  awk -F '\t' -v z="$z" '$3 == z { print $1; exit }' "$radio_zoneinfo/zone.tab"
}

# The words of a search made safe for the address.
radio_words() { jq -rn --arg w "$1" '$w | @uri'; }

# 1 when the directory could not be reached for either question: nothing found is not the same as nobody asked.
radio_find() {
  local w; w=$(radio_words "$1")
  local key; key=$(printf '%s' "$1" | tr '[:upper:]' '[:lower:]' | tr -c 'a-z0-9' '_' | cut -c1-40)
  # A name and a genre are both looked for, and the two answers made one; one answer is enough.
  local by_name by_tag missed=0
  by_name=$(radio_list "name-$key" "/json/stations/search?name=$w&hidebroken=true&order=clickcount&reverse=true&limit=40") || { by_name='[]'; missed=$((missed + 1)); }
  by_tag=$(radio_list "tag-$key" "/json/stations/search?tag=$w&hidebroken=true&order=clickcount&reverse=true&limit=40") || { by_tag='[]'; missed=$((missed + 1)); }
  (( missed < 2 )) || return 1
  printf '%s\n%s\n' "$by_name" "$by_tag" | jq -sc 'add | unique_by(.id) | sort_by(-.listeners) | .[:60]'
}

radio_near() {
  local cc; cc=$(radio_country)
  if [[ -n "$cc" ]]; then radio_list "near-$cc" "/json/stations/search?countrycode=$cc&hidebroken=true&order=clickcount&reverse=true&limit=60"
  else radio_list "world" "/json/stations/search?hidebroken=true&order=clickcount&reverse=true&limit=60"; fi
}

radio_world() { radio_list "world" "/json/stations/search?hidebroken=true&has_geo_info=true&order=clickcount&reverse=true&limit=120"; }

# One station, from the lists already read, else from the directory.
radio_station() {
  local found
  found=$(cat "$radio_cache"/list-*.json "$radio_kept" "$radio_heard" 2>/dev/null | jq -sc --arg id "$1" '[.[] | if type == "array" then .[] else . end | select(.id == $id)] | first // empty' 2>/dev/null || true)
  if [[ -n "$found" ]]; then printf '%s\n' "$found"; return 0; fi
  radio_ask "/json/stations/byuuid/$(radio_words "$1")" | radio_shape | jq -c 'first // empty'
}

# --- Playing ---

radio_socket() { printf '%s/mpv.sock' "$radio_room"; }

# What mpv says to one question over its socket, as JSON; nothing when it is not playing.
radio_mpv() {
  local sock; sock=$(radio_socket)
  [[ -S "$sock" ]] || return 1
  python3 -I - "$sock" "$1" <<'PY' 2>/dev/null
import json, socket, sys
s = socket.socket(socket.AF_UNIX)
s.settimeout(1.5)
s.connect(sys.argv[1])
s.sendall((sys.argv[2] + "\n").encode())
buf = b""
while True:
    chunk = s.recv(65536)
    if not chunk:
        break
    buf += chunk
    for line in buf.split(b"\n")[:-1]:
        msg = json.loads(line)
        if "error" in msg and "event" not in msg:
            print(json.dumps(msg))
            sys.exit(0)
    buf = buf.split(b"\n")[-1]
PY
}
radio_get() { radio_mpv "{\"command\": [\"get_property\", \"$1\"]}" | jq -c 'if has("data") then .data else empty end' 2>/dev/null; }

# Play a station: $1 its id. The directory is told it was played (its documentation asks for this: it is how
# stations become known), and gives the address to play. 1 when the station is not found or mpv is missing.
radio_play() {
  command -v mpv >/dev/null || { echo "Radio needs mpv" >&2; return 1; }
  local st url said
  st=$(radio_station "$1") || st=""
  [[ -n "$st" ]] || { echo "No station has the id $1" >&2; return 1; }
  said=$(radio_ask "/json/url/$(radio_words "$1")" 2>/dev/null || true)
  url=$(jq -r '.url // empty' <<< "$said" 2>/dev/null || true)
  [[ "$url" =~ ^https?:// ]] || url=$(jq -r .url <<< "$st")
  radio_stop >/dev/null 2>&1 || true
  # Music and the radio take turns (lib/music.sh): one sound at a time.
  local music_pid; music_pid=$(cat "${radio_room%/*}/music/mpv.pid" 2>/dev/null || true)
  if [[ "$music_pid" =~ ^[0-9]+$ ]]; then kill "$music_pid" 2>/dev/null || true; rm -f "${radio_room%/*}/music/mpv.pid" "${radio_room%/*}/music/mpv.sock"; fi
  mkdir -p "$radio_room" "$(dirname "$radio_heard")"; chmod 700 "$radio_room" 2>/dev/null || true
  jq -c --argjson at "$(date +%s)" '. + {since: $at}' <<< "$st" > "$radio_room/playing.json"
  # A session of its own, so it outlives the terminal or window that started it; where there is no setsid (a Mac,
  # for the tests) it plays all the same.
  local detach=(); command -v setsid >/dev/null 2>&1 && detach=(setsid)
  ${detach[@]+"${detach[@]}"} "${TAKUMI_MPV:-mpv}" --no-video --no-terminal --idle=no --force-window=no --cache=yes --demuxer-max-bytes=4MiB \
    --audio-client-name=Radio --title="Radio" --input-ipc-server="$(radio_socket)" --volume="${TAKUMI_RADIO_VOLUME:-100}" \
    -- "$url" </dev/null >/dev/null 2>&1 &
  echo $! > "$radio_room/mpv.pid"
  # It is heard only once radio_now finds it playing: a station that never starts is never offered as heard.
  jq -r '.name' <<< "$st"
}

# Heard: the last fifty, the newest last, each once. $1 the station, as playing.json keeps it.
radio_heard_add() {
  local id; id=$(jq -r '.id // empty' <<< "$1" 2>/dev/null) || id=""
  [[ -n "$id" ]] || return 0
  mkdir -p "$(dirname "$radio_heard")"
  { grep -vF "\"id\":\"$id\"" "$radio_heard" 2>/dev/null || true; jq -c 'del(.since, .heard)' <<< "$1"; } | tail -n 50 > "$radio_heard.part"
  mv "$radio_heard.part" "$radio_heard"
}

radio_stop() {
  local pid
  pid=$(cat "$radio_room/mpv.pid" 2>/dev/null) || return 1
  rm -f "$radio_room/mpv.pid" "$radio_room/playing.json"
  [[ "$pid" =~ ^[0-9]+$ ]] && kill "$pid" 2>/dev/null
  rm -f "$(radio_socket)"
  return 0
}

radio_pause() { radio_mpv '{"command": ["cycle", "pause"]}' >/dev/null; }

# What is playing now, as one JSON line: {playing, station, title, paused, codec, bitrate, buffering, since}.
# title is what the station says it is playing (its stream's own words, when it sends any).
radio_now() {
  local pid st
  pid=$(cat "$radio_room/mpv.pid" 2>/dev/null) || pid=""
  if [[ -z "$pid" ]] || ! kill -0 "$pid" 2>/dev/null; then
    [[ -n "$pid" ]] && rm -f "$radio_room/mpv.pid" "$radio_room/playing.json"
    echo '{"playing":false}'; return 0
  fi
  st=$(jq -c . "$radio_room/playing.json" 2>/dev/null) || st='null'
  [[ -n "$st" ]] || st='null'
  local meta paused codec rate cache
  meta=$(radio_get metadata || true); paused=$(radio_get pause || true)
  codec=$(radio_get audio-codec-name || true); rate=$(radio_get audio-bitrate || true); cache=$(radio_get paused-for-cache || true)
  # Whether it can be heard: mpv tries PipeWire first and leaves it only when PipeWire has no output to play on
  # (no speakers, headphones or HDMI it can use), so another output means it plays into nothing. ao-mute and
  # ao-volume are Radio's own stream in the Audio Deck. PipeWire's "Dummy Output", its stand-in when it found no
  # sound card, takes the sound and plays it nowhere too.
  local ao mute vol dummy=no
  ao=$(radio_get current-ao || true); mute=$(radio_get ao-mute || true); vol=$(radio_get ao-volume || true)
  if [[ "$ao" == *pipewire* && "$(wpctl inspect @DEFAULT_AUDIO_SINK@ 2>/dev/null || true)" == *'node.name = "auto_null"'* ]]; then dummy=yes; fi
  jq -e . >/dev/null 2>&1 <<< "${meta:-null}" || meta=null
  # Playing: mpv decodes its sound (it knows the codec). Only now is it heard, once (playing.json says so).
  if [[ -n "${codec:-}" && "$codec" != null && "$st" != null ]] && ! jq -e '.heard == true' >/dev/null 2>&1 <<< "$st"; then
    radio_heard_add "$st"
    st=$(jq -c '. + {heard: true}' <<< "$st")
    printf '%s\n' "$st" > "$radio_room/playing.json.part"
    if [[ -f "$radio_room/mpv.pid" ]]; then mv "$radio_room/playing.json.part" "$radio_room/playing.json"; else rm -f "$radio_room/playing.json.part"; fi
  fi
  st=$(jq -c 'if type == "object" then del(.heard) else . end' <<< "$st")
  jq -cn --argjson st "$st" --argjson meta "${meta:-null}" --arg paused "${paused:-false}" --arg codec "${codec:-}" \
    --arg rate "${rate:-0}" --arg cache "${cache:-false}" --arg ao "${ao:-}" --arg mute "${mute:-false}" --arg vol "${vol:-}" --arg dummy "$dummy" '
    {playing: true, station: $st, since: ($st.since // null),
     title: (($meta // {}) | (.["icy-title"] // .title // .StreamTitle // "") | gsub("^\\s+|\\s+$"; "")),
     paused: ($paused == "true"), buffering: ($cache == "true"),
     codec: (($codec | fromjson? // $codec) // ""), bitrate: ((($rate | tonumber? // 0) / 1000) | round),
     quiet: (($ao | fromjson? // $ao) as $out
             | if $codec == "" or $out == null or $out == "" then ""
               elif $out != "pipewire" or $dummy == "yes" then "nowhere"
               elif $mute == "true" or (($vol | tonumber? // 1) == 0) then "muted"
               else "" end)}'
}

# Kept stations: a line each, the newest last.
radio_keep() {
  local st; st=$(radio_station "$1") || st=""
  [[ -n "$st" ]] || return 1
  mkdir -p "$(dirname "$radio_kept")"
  { grep -vF "\"id\":\"$1\"" "$radio_kept" 2>/dev/null || true; jq -c 'del(.since)' <<< "$st"; } > "$radio_kept.part"
  mv "$radio_kept.part" "$radio_kept"
}
radio_forget() {
  [[ -f "$radio_kept" ]] || return 1
  grep -qF "\"id\":\"$1\"" "$radio_kept" || return 1
  grep -vF "\"id\":\"$1\"" "$radio_kept" > "$radio_kept.part" || true
  mv "$radio_kept.part" "$radio_kept"
}
# Each as one JSON array, the newest first; [] when there is none yet.
radio_kept_list() { [[ -s "$radio_kept" ]] && jq -sc 'reverse' "$radio_kept" 2>/dev/null || echo '[]'; }
radio_heard_list() { [[ -s "$radio_heard" ]] && jq -sc 'reverse' "$radio_heard" 2>/dev/null || echo '[]'; }
