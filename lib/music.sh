# Music: the songs in your Music folder, by album and artist, played by mpv (https://mpv.io/manual/stable/).
# Sourced, not run; bash 3.2 (the tests use fakes on macOS). See docs/music.md.
#
# The index is a line of JSON a song, read from the files' own tags by ffprobe
# (https://ffmpeg.org/ffprobe.html) and kept in the cache; a song is read again only when its file changed
# (its time and size), so opening Music after the first time reads nothing but what is new. A song without tags
# takes its name from its file ("03 - Blue in Green.flac" is "Blue in Green", track 3) and its album and artist
# from its folders (Artist/Album/song). An album's picture is the folder's cover, folder or front image, else the
# picture inside its first song, made once into a small JPEG in the cache. Nothing leaves this computer.
#
# Playing is mpv on its own, as the radio is (lib/radio.sh): it keeps playing with the window closed, shows in
# the Audio Deck as "Music", and is asked what it plays through its own socket. Music and the radio take turns:
# one starting stops the other.

music_cache="${XDG_CACHE_HOME:-$HOME/.cache}/takumi/music"
music_index="$music_cache/index.jsonl"
music_covers="$music_cache/covers"
music_room="${XDG_RUNTIME_DIR:-/tmp}/takumi/music"
music_last="${XDG_STATE_HOME:-$HOME/.local/state}/takumi/music/last-album"   # the album played last, by its id
music_exts="mp3 flac m4a aac ogg oga opus wav aif aiff wma alac ape mka"

# The Music folder: XDG's, or ~/Music.
music_root() {
  local d; d=$(xdg-user-dir MUSIC 2>/dev/null || true)
  [[ -n "$d" && "$d" != "$HOME" ]] || d="$HOME/Music"
  printf '%s\n' "$d"
}

# A file's time and size, "<seconds> <bytes>", on GNU's stat or BSD's.
music_stat() { stat -c '%Y %s' -- "$1" 2>/dev/null || stat -f '%m %z' -- "$1" 2>/dev/null; }

# An album's id: a short number from its artist and its name.
music_key() { printf '%s' "$1" | cksum | cut -d ' ' -f 1; }

# The songs in the Music folder, "<seconds>\t<bytes>\t<path>" a line: GNU find says it at once, else stat
# says it a file at a time.
music_listing() {
  local root e f st args=()
  root=$(music_root)
  [[ -d "$root" ]] || return 0
  for e in $music_exts; do args+=(-o -iname "*.$e"); done
  {
    if find "$root" -maxdepth 0 -printf '' >/dev/null 2>&1; then
      find "$root" \( -name '.*' -prune \) -o -type f \( -false "${args[@]}" \) -printf '%T@\t%s\t%p\n' 2>/dev/null
    else
      find "$root" \( -name '.*' -prune \) -o -type f \( -false "${args[@]}" \) -print 2>/dev/null | while IFS= read -r f; do
        st=$(music_stat "$f") || continue
        printf '%s\t%s\t%s\n' "${st% *}" "${st#* }" "$f"
      done
    fi
  } | LC_ALL=C sort -t $'\t' -k3
}

# music_probe <file> <mtime> <size>: the song as one line of the index.
music_probe() {
  local f=$1 root rel dir up said
  root=$(music_root); rel=${f#"$root"/}
  dir=""; up=""
  if [[ "$rel" == */* ]]; then dir=${rel%/*}; dir=${dir##*/}; fi
  if [[ "$rel" == */*/* ]]; then up=${rel%/*/*}; up=${up##*/}; fi
  said=$(ffprobe -v quiet -print_format json -show_entries 'format=duration:format_tags:stream_tags' -- "$f" 2>/dev/null || true)
  jq -e . >/dev/null 2>&1 <<< "$said" || said='{}'
  jq -c --arg p "$f" --arg m "$2" --arg z "$3" --arg file "${f##*/}" --arg dir "$dir" --arg up "$up" '
    def clean: if type == "string" then gsub("^\\s+|\\s+$"; "") else "" end;
    def num: (clean | capture("^(?<n>[0-9]+)") | .n | tonumber)? // null;
    ([.format.tags // {}] + [.streams // [] | .[] | .tags // {}] | add // {} | with_entries(.key |= ascii_downcase)) as $t
    | ($file | sub("\\.[^.]+$"; "")) as $base
    | ($base | capture("^(?<n>[0-9]{1,3})[ ._-]+(?<rest>.+)$") // null) as $numbered
    | {p: $p, m: ($m | tonumber), z: ($z | tonumber),
       t: (($t.title | clean) as $x | if $x != "" then $x elif $numbered then $numbered.rest else $base end),
       a: (($t.artist | clean) as $x | if $x != "" then $x elif $up != "" then $up else "" end),
       aa: (($t.album_artist // $t.albumartist // $t["album artist"]) | clean),
       b: (($t.album | clean) as $x | if $x != "" then $x else $dir end),
       n: (($t.track | num) // ($numbered.n | tonumber?) // null),
       d: (($t.disc // $t.discnumber) | num),
       y: (($t.date // $t.year) | num | if . != null and . > 999 and . < 10000 then . else null end),
       s: ((.format.duration // "0") | tonumber? // 0 | floor)}' <<< "$said"
}

# music_cover <id> <song>: the album's picture, made once: the folder's image, else the song's own picture.
music_cover() {
  local id=$1 f=$2 dir img n
  [[ -e "$music_covers/$id.jpg" || -e "$music_covers/$id.none" ]] && return 0
  mkdir -p "$music_covers"
  dir=${f%/*}; img=""
  for n in cover folder front album Cover Folder Front Album COVER FOLDER; do
    for e in jpg jpeg png webp JPG JPEG PNG; do [[ -f "$dir/$n.$e" ]] && { img="$dir/$n.$e"; break 2; }; done
  done
  if [[ -n "$img" ]]; then
    ffmpeg -nostdin -v quiet -y -i "$img" -vf 'scale=480:480:force_original_aspect_ratio=increase,crop=480:480' -frames:v 1 "$music_covers/$id.jpg" 2>/dev/null || true
  else
    ffmpeg -nostdin -v quiet -y -i "$f" -an -vf 'scale=480:480:force_original_aspect_ratio=increase,crop=480:480' -frames:v 1 "$music_covers/$id.jpg" 2>/dev/null || true
  fi
  [[ -s "$music_covers/$id.jpg" ]] || { rm -f "$music_covers/$id.jpg"; : > "$music_covers/$id.none"; }
}

# Bring the index up to date: songs gone leave it, songs new or changed are read, the rest kept as they were
# (one pass of jq over the old index and the folder). Prints how many were read.
music_scan() {
  local line key m z f read=0 listing
  mkdir -p "$music_cache"
  [[ -f "$music_index" ]] || : > "$music_index"
  listing="$music_cache/listing.part"
  music_listing > "$listing"
  : > "$music_index.part"
  while IFS= read -r line; do
    [[ -n "$line" ]] || continue
    if [[ "$line" == '{"probe":'* ]]; then
      IFS=$'\t' read -r m z f <<< "$(jq -r '.probe | [.m, .z, .p] | @tsv' <<< "$line")"
      line=$(music_probe "$f" "$m" "$z") || continue
      key=$(jq -r '(if .aa != "" then .aa else .a end) + "\u0001" + .b' <<< "$line")
      line=$(jq -c --arg k "$(music_key "$key")" '. + {k: $k}' <<< "$line")
      music_cover "$(jq -r .k <<< "$line")" "$f"
      read=$((read + 1))
    fi
    printf '%s\n' "$line" >> "$music_index.part"
  done <<< "$(jq -cn --slurpfile old "$music_index" --rawfile now "$listing" '
    ($old | map({(.p + "\t" + (.m | tostring) + "\t" + (.z | tostring)): .}) | add // {}) as $o
    | $now | split("\n")[] | select(. != "") | split("\t")
    | {m: (.[0] | tonumber | floor), z: (.[1] | tonumber), p: (.[2:] | join("\t"))}
    | $o[.p + "\t" + (.m | tostring) + "\t" + (.z | tostring)] // {probe: .}' 2>/dev/null)"
  mv "$music_index.part" "$music_index"
  rm -f "$listing"
  echo "$read"
}

# The albums that have a picture, as one JSON object {id: path}.
music_cover_map() {
  local f out='{}'
  for f in "$music_covers"/*.jpg; do
    [[ -s "$f" ]] || continue
    out=$(jq -c --arg id "$(basename "$f" .jpg)" --arg f "$f" '. + {($id): $f}' <<< "$out")
  done
  printf '%s\n' "$out"
}

# The library as one JSON object: {albums: [{id, title, artist, year, cover, seconds, songs: [{p, t, a, n, d, s}]}],
# songs, seconds}. Albums by artist, then year, then name; songs by disc and track.
music_library() {
  jq -sc --argjson covers "$(music_cover_map)" '
    group_by(.k)
    | map({id: .[0].k, title: (.[0].b | if . == "" then "Songs" else . end),
           artist: ((map(select(.aa != "")) | first | .aa) // (map(.a) | unique | if length == 1 then .[0] elif length == 0 then "" else "Various artists" end)),
           year: (map(.y // empty) | max // null),
           cover: ($covers[.[0].k] // ""),
           added: (map(.m) | max),
           seconds: (map(.s) | add),
           songs: (sort_by([(.d // 1), (.n // 999), (.t | ascii_downcase)]) | map({p, t, a, n, d, s}))})
    | sort_by([(.artist | ascii_downcase), (.year // 0), (.title | ascii_downcase)])
    | {albums: ., songs: (map(.songs | length) | add // 0), seconds: (map(.seconds) | add // 0)}' "$music_index" 2>/dev/null \
    || echo '{"albums":[],"songs":0,"seconds":0}'
}

# --- Playing ---

music_socket() { printf '%s/mpv.sock' "$music_room"; }

# music_ask <JSON array of commands>: mpv's answers over its socket, as one JSON array, in the same order.
music_ask() {
  local sock; sock=$(music_socket)
  [[ -S "$sock" ]] || return 1
  python3 -I - "$sock" "$1" "${2:-}" <<'PY' 2>/dev/null
import json, socket, sys
s = socket.socket(socket.AF_UNIX)
s.settimeout(1.5)
s.connect(sys.argv[1])
cmds = json.loads(sys.argv[2])
for i, c in enumerate(cmds):
    s.sendall((json.dumps({"command": c, "request_id": i + 1}) + "\n").encode())
out, seen, buf = [None] * len(cmds), set(), b""
while len(seen) < len(cmds):
    chunk = s.recv(65536)
    if not chunk:
        break
    buf += chunk
    *lines, buf = buf.split(b"\n")
    for line in lines:
        if not line.strip():
            continue
        m = json.loads(line)
        rid = m.get("request_id")
        if "event" in m or not rid or rid in seen:
            continue
        if sys.argv[3] == "strict" and m.get("error") != "success":
            sys.exit(1)
        seen.add(rid)
        out[rid - 1] = m.get("data")
if sys.argv[3] == "strict" and len(seen) != len(cmds):
    sys.exit(1)
print(json.dumps(out))
PY
}

# music_play <queue file> <start> [shuffle]: mpv plays the songs listed, a path a line, from the start'th (0 first).
# The radio stops first: one sound at a time.
music_play() {
  command -v mpv >/dev/null || command -v "${TAKUMI_MPV:-mpv}" >/dev/null || { echo "Music needs mpv" >&2; return 1; }
  local queue=$1 start=${2:-0} shuffle=${3:-} radio_pid
  radio_pid=$(cat "${music_room%/*}/radio/mpv.pid" 2>/dev/null || true)
  if [[ "$radio_pid" =~ ^[0-9]+$ ]]; then kill "$radio_pid" 2>/dev/null || true; rm -f "${music_room%/*}/radio/"{mpv.pid,mpv.sock,playing.json}; fi
  music_stop >/dev/null 2>&1 || true
  mkdir -p "$music_room"; chmod 700 "$music_room" 2>/dev/null || true
  [[ "$queue" == "$music_room/queue.txt" ]] || cp "$queue" "$music_room/queue.txt"
  local more=() alone=(); [[ "$shuffle" == shuffle ]] && more=(--shuffle)
  command -v setsid >/dev/null && alone=(setsid)
  ${alone[@]+"${alone[@]}"} "${TAKUMI_MPV:-mpv}" --no-video --no-terminal --idle=no --force-window=no --audio-display=no \
    --audio-client-name=Music --title=Music --input-ipc-server="$(music_socket)" --volume="${TAKUMI_MUSIC_VOLUME:-100}" \
    --playlist-start="$start" ${more[@]+"${more[@]}"} --playlist="$music_room/queue.txt" </dev/null >/dev/null 2>&1 &
  echo $! > "$music_room/mpv.pid"
  [[ "$shuffle" == shuffle ]] && : > "$music_room/shuffle" || rm -f "$music_room/shuffle"
  return 0
}

music_stop() {
  local pid
  pid=$(cat "$music_room/mpv.pid" 2>/dev/null) || return 1
  rm -f "$music_room/mpv.pid" "$music_room/shuffle"
  [[ "$pid" =~ ^[0-9]+$ ]] && kill "$pid" 2>/dev/null
  rm -f "$(music_socket)"
  return 0
}

music_running() {
  local pid; pid=$(cat "$music_room/mpv.pid" 2>/dev/null) || return 1
  [[ "$pid" =~ ^[0-9]+$ ]] && kill -0 "$pid" 2>/dev/null
}

# music_repeat: off, all or one, as mpv has it now (loop-file over loop-playlist); off when nothing plays.
music_repeat() {
  local said; said=$(music_ask '[["get_property","loop-file"],["get_property","loop-playlist"]]' 2>/dev/null || true)
  jq -r 'if (.[0] // false) != false and .[0] != "no" then "one" elif (.[1] // false) != false and .[1] != "no" then "all" else "off" end' \
    <<< "${said:-[false,false]}" 2>/dev/null || echo off
}

# music_remember <album id>: the album played last, which the window offers when nothing plays.
music_remember() {
  [[ -n "$1" ]] || return 0
  mkdir -p "${music_last%/*}" && printf '%s\n' "$1" > "$music_last"
}

# What plays now, as one JSON line: {playing, paused, at, length, place, count, shuffle, repeat, quiet, song, next}:
# repeat is off, all or one; song is
# the index's line for it with its album's picture, next the five songs after it. quiet is "" when it can be heard,
# "nowhere" when there is nothing to play on, "muted" when Music is muted in the Audio Deck.
music_now() {
  if ! music_running; then
    rm -f "$music_room/mpv.pid" "$(music_socket)" 2>/dev/null
    echo '{"playing":false}'; return 0
  fi
  # A download can start before the library has ever been indexed.
  local said index=$music_index
  [[ -r "$index" ]] || index=/dev/null
  said=$(music_ask '[["get_property","pause"],["get_property","time-pos"],["get_property","duration"],["get_property","playlist-pos"],["get_property","playlist"],["get_property","current-ao"],["get_property","ao-mute"],["get_property","ao-volume"],["get_property","loop-file"],["get_property","loop-playlist"]]' || true)
  jq -e 'type == "array"' >/dev/null 2>&1 <<< "${said:-}" || said='[false,0,0,0,[],null,null,null,false,false]'
  # Whether it can be heard, as Radio says it (lib/radio.sh, radio_now): mpv leaves PipeWire only when PipeWire has
  # no output to play on, so another output plays into nothing, and so does PipeWire's "Dummy Output", its
  # stand-in when it found no sound card. ao-mute and ao-volume are Music's own stream in the Audio Deck.
  local dummy=no
  if [[ "$(jq -r '.[5] // ""' <<< "$said" 2>/dev/null)" == *pipewire* && "$(wpctl inspect @DEFAULT_AUDIO_SINK@ 2>/dev/null || true)" == *'node.name = "auto_null"'* ]]; then dummy=yes; fi
  jq -c --argjson said "$said" --argjson covers "$(music_cover_map)" --arg shuffle "$([[ -e "$music_room/shuffle" ]] && echo yes)" --arg dummy "$dummy" -s '
    def song($by; $f): ($by[$f] // {p: $f, t: ($f | sub("^.*/"; "") | sub("\\.[^.]+$"; "")), a: "", b: "", s: 0, k: ""})
                       | {p, t, a, b, s, k, cover: ($covers[.k] // "")};
    (map({(.p): .}) | add // {}) as $by
    | $said as [$paused, $at, $length, $place, $list, $ao, $mute, $vol, $loopFile, $loopList]
    | ($list // []) as $list
    | {playing: true, paused: ($paused == true), at: (($at // 0) | floor), length: (($length // 0) | floor),
     place: ($place // 0), count: ($list | length), shuffle: ($shuffle == "yes"),
     repeat: (if ($loopFile // false) != false and $loopFile != "no" then "one"
              elif ($loopList // false) != false and $loopList != "no" then "all" else "off" end),
     quiet: (if $ao == null or $ao == "" then ""
             elif $ao != "pipewire" or $dummy == "yes" then "nowhere"
             elif $mute == true or ($vol == 0) then "muted"
             else "" end),
     song: (if ($place // -1) >= 0 and ($place // -1) < ($list | length) then song($by; $list[$place].filename) else null end),
     next: [$list[(($place // 0) + 1):(($place // 0) + 6)][] | song($by; .filename)]}' "$index" 2>/dev/null \
    || echo '{"playing":true,"paused":false,"song":null,"next":[]}'
}
