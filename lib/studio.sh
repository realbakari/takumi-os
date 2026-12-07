#!/usr/bin/env bash
# Capture Studio's work: the library of what you captured, its small pictures, and blurring faces and numbers.
# Sourced by commands/studio/*, after lib/capture.sh (where screenshots and recordings are saved), not run; runs
# on bash 3.2 (the tests use fake tools on macOS). The window, shell/apps/studio.qml, shows and asks; these do.
# See docs/capture.md, "Capture Studio".
#
# The library is every picture in ~/Pictures/Screenshots, every video in ~/Videos/Recordings, and the recordings
# of you in ~/Videos ("Recording <date>.mp4" and what was made from them), newest first. One line each:
#   <path> TAB <kind> TAB <modified, epoch seconds> TAB <bytes> TAB <small picture or ""> TAB <width> TAB <height> TAB <seconds or "">
# kind is shot (a picture), screen (a screen recording) or camera (a recording of you). The small pictures and what
# was measured about each file live in ~/.cache/takumi/capture, named by the file, its time and its size, so a file
# that changes gets a new one.

studio_cache="$HOME/.cache/takumi/capture"
studio_run="${XDG_RUNTIME_DIR:-$HOME/.local/state/takumi}"
studio_select="$studio_run/takumi-studio.select"   # a capture to select, written by takumi studio open <file>
studio_limit=${TAKUMI_STUDIO_LIMIT:-500}            # the newest this many; older ones stay in Files
studio_thumb_px=480                                 # the small picture's longest side

studio_lower() { printf '%s' "$1" | tr '[:upper:]' '[:lower:]'; }

# studio_kind_of <file>: picture or video by its ending, in any case; nothing for anything else. studio_kind sets
# studio_kind_is instead of printing, for the library's loop, which runs often and forks nothing per file.
studio_kind() {
  local f=$1
  studio_kind_is=""
  case "$f" in *.[Pp][Nn][Gg] | *.[Jj][Pp][Gg] | *.[Jj][Pp][Ee][Gg] | *.[Ww][Ee][Bb][Pp]) studio_kind_is=picture ;;
               *.[Mm][Pp]4 | *.[Mm][Kk][Vv] | *.[Ww][Ee][Bb][Mm] | *.[Mm][Oo][Vv]) studio_kind_is=video ;; esac
  return 0
}
studio_kind_of() { studio_kind "$1"; [[ -z "$studio_kind_is" ]] || printf '%s\n' "$studio_kind_is"; }

# The folders: screenshots (niri's screenshot-path), screen recordings, and Videos, where "Record me" saves.
studio_videos() { local r; r=$(capture_videos); printf '%s\n' "${r%/*}"; }

# The file a recording is writing now: left out until it is saved.
studio_recording_file() {
  local pid start file
  capture_running || return 0
  read -r pid start file < "$capture_marker" || true
  [[ -n "${file:-}" ]] && printf '%s\n' "$file"
  return 0
}

# GNU stat on Linux, BSD stat in the tests on a Mac: "<epoch> <bytes> <path>" for each file.
studio_stat() {
  if stat -c %Y / >/dev/null 2>&1; then stat -c '%Y %s %n' -- "$@" 2>/dev/null
  else stat -f '%m %z %N' -- "$@" 2>/dev/null; fi
  return 0
}

# studio_files: "<epoch> <bytes> <kind> <path>" for every capture, newest first, at most studio_limit.
studio_files() {
  local shots screen vids busy f files=() line epoch bytes kind
  shots=$(capture_shots); screen=$(capture_videos); vids=$(studio_videos); busy=$(studio_recording_file)
  for f in "$shots"/* "$screen"/* "$vids"/Recording\ *; do
    [[ -f "$f" && "$f" != "$busy" ]] || continue
    case "${f##*/}" in .*) continue ;; esac
    studio_kind "$f"
    if [[ "$f" == "$shots"/* ]]; then [[ $studio_kind_is == picture ]] || continue; else [[ $studio_kind_is == video ]] || continue; fi
    files+=("$f")
  done
  (( ${#files[@]} )) || return 0
  studio_stat "${files[@]}" | sort -rn -k1,1 | head -n "$studio_limit" | while IFS= read -r line; do
    epoch=${line%% *}; line=${line#* }; bytes=${line%% *}; f=${line#* }
    case "$f" in "$shots"/*) kind=shot ;; "$screen"/*) kind=screen ;; *) kind=camera ;; esac
    printf '%s %s %s %s\n' "$epoch" "$bytes" "$kind" "$f"
  done
}

# studio_known <file>: true when it is in the library: a picture in Screenshots, a video in Recordings, a
# recording of you in Videos. What the window and Intent may copy, blur or move to the Trash.
studio_known() {
  local f=$1 shots screen vids
  [[ -f "$f" ]] || return 1
  case "$f" in /*) ;; *) f="$PWD/$f" ;; esac
  shots=$(capture_shots); screen=$(capture_videos); vids=$(studio_videos)
  case "$f" in */../* | */./*) return 1 ;; esac
  case "${f%/*}:$(studio_kind_of "$f")" in
    "$shots:picture" | "$screen:video") return 0 ;;
    "$vids:video") [[ "${f##*/}" == Recording\ * ]] ;;
    *) return 1 ;;
  esac
}

# What is cached about a capture is named by "<path>|<modified>|<bytes>" hashed (djb2, kept under 2^32) and its
# length, in awk, so the window's read every few seconds is one awk over the whole library, not a process per file.
studio_hash_awk='
  BEGIN { for (i = 1; i < 256; i++) ord[sprintf("%c", i)] = i }
  function key(s,  i, x) { x = 5381; for (i = 1; i <= length(s); i++) x = (x * 33 + ord[substr(s, i, 1)]) % 4294967296; return x "-" length(s) }'

# studio_key <path> <epoch> <bytes>: the name of what is cached about it.
studio_key() { STUDIO_KEY="$1|$2|$3" LC_ALL=C awk "$studio_hash_awk"' BEGIN { print key(ENVIRON["STUDIO_KEY"]) }'; }

# ImageMagick 7 is `magick`; 6 was `convert` and `identify`.
studio_im() { if command -v magick >/dev/null; then echo magick; elif command -v convert >/dev/null; then echo convert; fi; }

# studio_measure <path> <kind>: "<width> <height> <seconds>" (seconds empty for a picture). Nothing when it cannot be read.
studio_measure() {
  local f=$1 im wh dur=""
  if [[ $2 == shot ]]; then
    im=$(studio_im)
    case "$im" in
      magick) wh=$(magick identify -format '%w %h\n' "${f}[0]" 2>/dev/null | head -n 1) ;;
      convert) wh=$(identify -format '%w %h\n' "${f}[0]" 2>/dev/null | head -n 1) ;;
      *) wh="" ;;
    esac
  else
    command -v ffprobe >/dev/null || return 0
    wh=$(ffprobe -v error -select_streams v:0 -show_entries stream=width,height -of csv=p=0:s=' ' "$f" 2>/dev/null | head -n 1)
    dur=$(ffprobe -v error -show_entries format=duration -of default=noprint_wrappers=1:nokey=1 "$f" 2>/dev/null | head -n 1)
    [[ "$dur" =~ ^[0-9]+(\.[0-9]+)?$ ]] || dur=""
  fi
  [[ "$wh" =~ ^[0-9]+\ [0-9]+$ ]] || wh="0 0"
  printf '%s %s\n' "$wh" "$dur"
}

# studio_thumb <path> <kind> <out>: its small picture, at most studio_thumb_px on the longest side, as a JPEG. A
# video's is a frame a second in (or its first, for a shorter one).
studio_thumb() {
  local f=$1 out=$3 im px=$studio_thumb_px
  if [[ $2 == shot ]]; then
    im=$(studio_im)
    if [[ -n "$im" ]]; then
      "$im" "${f}[0]" -auto-orient -thumbnail "${px}x${px}>" -background white -flatten -quality 82 "$out" 2>/dev/null && [[ -s "$out" ]] && return 0
    fi
  fi
  command -v ffmpeg >/dev/null || return 1
  local at
  for at in 1 0; do
    [[ $2 == shot && $at == 1 ]] && continue
    ffmpeg -nostdin -hide_banner -loglevel error -y -ss "$at" -i "$f" -frames:v 1 \
      -vf "scale='if(gt(iw,ih),min($px,iw),-2)':'if(gt(iw,ih),-2,min($px,ih))'" -q:v 4 "$out" </dev/null 2>/dev/null && [[ -s "$out" ]] && return 0
  done
  rm -f "$out"
  return 1
}

# studio_index: studio_files' lines as the library's, from what is cached, in one awk: whether anything is cached
# about it yet (1 or 0) and its key, then the library's eight fields. A capture's "<key>.meta" holds its width, height,
# seconds and whether its small picture "<key>.jpg" was made (1 or 0), tab-separated; it is written last, so a
# capture with a meta has been looked at whole.
studio_index() {
  STUDIO_CACHE=$studio_cache LC_ALL=C awk "$studio_hash_awk"'
    {
      epoch = $1; bytes = $2; kind = $3; p = $0; sub(/^[^ ]+ [^ ]+ [^ ]+ /, "", p)
      k = key(p "|" epoch "|" bytes); mf = ENVIRON["STUDIO_CACHE"] "/" k ".meta"
      w = 0; h = 0; s = ""; th = ""; known = 0
      if ((getline m < mf) > 0) {
        n = split(m, a, "\t"); known = 1
        w = a[1] + 0; h = a[2] + 0; s = a[3]; if (n >= 4 && a[4] == "1") th = ENVIRON["STUDIO_CACHE"] "/" k ".jpg"
      }
      close(mf)
      printf "%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n", known, k, p, kind, epoch, bytes, th, w, h, s
    }'
}

# studio_make <path> <kind> <key>: its small picture and measures, into the cache.
studio_make() {
  local f=$1 kind=$2 key=$3 wh_w="" wh_h="" dur="" ok=0
  mkdir -p "$studio_cache"
  read -r wh_w wh_h dur <<< "$(studio_measure "$f" "$kind")" || true
  studio_thumb "$f" "$kind" "$studio_cache/$key.jpg" && ok=1
  printf '%s\t%s\t%s\t%s\n' "${wh_w:-0}" "${wh_h:-0}" "${dur:-}" "$ok" > "$studio_cache/$key.meta"
}

# studio_forget <file>: what is cached about it goes (it was moved to the Trash).
studio_forget() {
  local line epoch bytes
  line=$(studio_stat "$1"); epoch=${line%% *}; line=${line#* }; bytes=${line%% *}
  [[ -n "$epoch" ]] || return 0
  local key; key=$(studio_key "$1" "$epoch" "$bytes")
  rm -f "$studio_cache/$key".* "$studio_cache/$key"-hidden.png
}

# --- Blurring faces and numbers ---

# studio_blurred_name <picture>: where its blurred copy goes, beside it and never over anything:
# "shot (blurred).png", then "shot (blurred 2).png".
studio_blurred_name() {
  local d b out n=2
  d=$(dirname "$1"); b=$(basename "$1"); b=${b%.*}
  out="$d/$b (blurred).png"
  while [[ -e "$out" ]]; do out="$d/$b (blurred $n).png"; n=$((n + 1)); done
  printf '%s\n' "$out"
}

# studio_cell <width> <height>: the size of the squares a hidden part is made of: a ninetieth of the picture's
# shorter side, never under 8 pixels, so words and faces of any size come out as a few blocks.
studio_cell() { awk -v w="$1" -v h="$2" 'BEGIN { s = (w < h) ? w : h; c = int(s / 90 + 0.5); if (c < 8) c = 8; print c }'; }

# studio_hidden <picture> <out>: the whole picture as it looks where it is hidden: squares of studio_cell, each
# mixed with its neighbours before it is drawn large, and the edges softened, so the squares cannot be worked back
# to what was under them. The window shows this inside each part that will be hidden, and saving copies exactly
# these pixels there.
studio_hidden() {
  local f=$1 out=$2 im wh w h c sw sh
  im=$(studio_im); [[ -n "$im" ]] || return 1
  wh=$(studio_measure "$f" shot); w=${wh%% *}; h=${wh#* }; h=${h%% *}
  [[ "$w" -gt 0 && "$h" -gt 0 ]] 2>/dev/null || return 1
  c=$(studio_cell "$w" "$h"); sw=$(( (w + c - 1) / c )); sh=$(( (h + c - 1) / c ))
  "$im" "${f}[0]" -auto-orient -scale "${sw}x${sh}!" -blur 0x0.8 -scale "${w}x${h}!" -blur "0x$(( c / 4 ))" "$out" 2>/dev/null && [[ -s "$out" ]]
}

# studio_find_text <picture>: numbers, email addresses and card numbers in the words tesseract reads, one line
# each: "<kind> TAB <x> TAB <y> TAB <width> TAB <height> TAB <the words>", kind number, email or card.
# Words on one line that are all digits and the marks between them (+ ( ) . / -) are taken together, so
# "+44 20 7946 0958" or "4242 4242 4242 4242" is one part; a run is kept with five digits or more (a year or a time
# alone is not hidden). A run of 13 to 19 digits that passes the Luhn check is a card number. A word with six digits
# or more among letters (an IBAN, an order number) counts too. A date written 2026-12-07 does not.
studio_find_text() {
  command -v tesseract >/dev/null || return 1
  tesseract "$1" stdout -l "${TAKUMI_OCR_LANGS:-eng}" tsv 2>/dev/null | LC_ALL=C awk -F '\t' '
    function digits(s,  t) { t = s; gsub(/[^0-9]/, "", t); return t }
    function luhn(d,  i, n, s, x, alt) {
      n = length(d); if (n < 13 || n > 19) return 0
      s = 0; alt = 0
      for (i = n; i >= 1; i--) { x = substr(d, i, 1) + 0; if (alt) { x *= 2; if (x > 9) x -= 9 } s += x; alt = !alt }
      return s % 10 == 0
    }
    function grow(i) {
      if (!open) { bx = L[i]; by = T[i]; ex = L[i] + W[i]; ey = T[i] + H[i]; txt = X[i]; open = 1; return }
      if (L[i] < bx) bx = L[i]; if (T[i] < by) by = T[i]
      if (L[i] + W[i] > ex) ex = L[i] + W[i]; if (T[i] + H[i] > ey) ey = T[i] + H[i]
      txt = txt " " X[i]
    }
    function out(kind) { printf "%s\t%d\t%d\t%d\t%d\t%s\n", kind, bx - 3, by - 3, ex - bx + 6, ey - by + 6, txt }
    function close_run(  d) {
      if (!open) return
      d = digits(txt); open = 0
      if (length(d) >= 13 && luhn(d)) out("card"); else if (length(d) >= 5) out("number")
    }
    function line_done(  i, w, bare) {
      open = 0
      for (i = 1; i <= nw; i++) {
        w = X[i]; bare = w; sub(/[.,;:!?)]+$/, "", bare); sub(/^[(]+/, "", bare)
        if (w ~ /@/ && w ~ /@[^@]*[.][A-Za-z][A-Za-z]/ && length(w) >= 5) { close_run(); bx = L[i]; by = T[i]; ex = L[i] + W[i]; ey = T[i] + H[i]; txt = w; out("email"); continue }
        if (bare ~ /^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]$/ || (bare ~ /^[0-9:]+$/ && bare ~ /:/)) { close_run(); continue }
        if (bare ~ /[0-9]/ && bare ~ "^[+(]?[0-9()./-]+$") { grow(i); continue }
        close_run()
        if (length(digits(bare)) >= 6) { bx = L[i]; by = T[i]; ex = L[i] + W[i]; ey = T[i] + H[i]; txt = w; open = 0; out("number") }
      }
      close_run(); nw = 0
    }
    NR == 1 { next }
    $1 != 5 || $12 == "" || $12 ~ /^[ ]+$/ { next }
    {
      k = $3 "-" $4 "-" $5
      if (k != key && nw) line_done()
      key = k; nw++; L[nw] = $7 + 0; T[nw] = $8 + 0; W[nw] = $9 + 0; H[nw] = $10 + 0; X[nw] = $12
    }
    END { if (nw) line_done() }' | awk -F '\t' '{ if ($2 < 0) $2 = 0; if ($3 < 0) $3 = 0; print }' OFS='\t'
}

# The face finder: OpenCV's frontal face model, from Arch's python-opencv, when it is installed.
studio_face_model() {
  local m
  for m in "${TAKUMI_FACE_MODEL:-}" /usr/share/opencv4/haarcascades/haarcascade_frontalface_default.xml \
           /usr/share/opencv/haarcascades/haarcascade_frontalface_default.xml; do
    [[ -n "$m" && -f "$m" ]] && { printf '%s\n' "$m"; return 0; }
  done
  return 1
}
studio_can_find_faces() { command -v python3 >/dev/null && studio_face_model >/dev/null && python3 -I -c 'import cv2' 2>/dev/null; }

# studio_find_faces <picture>: "face TAB x TAB y TAB width TAB height TAB" for each face, a little larger than
# the face itself so hair and the edge of the jaw go too. Returns 1 when faces cannot be looked for.
studio_find_faces() {
  local model
  studio_can_find_faces || return 1
  model=$(studio_face_model)
  python3 -I - "$1" "$model" <<'PY' 2>/dev/null
import sys, cv2
img = cv2.imread(sys.argv[1])
if img is None:
    sys.exit(1)
grey = cv2.equalizeHist(cv2.cvtColor(img, cv2.COLOR_BGR2GRAY))
finder = cv2.CascadeClassifier(sys.argv[2])
h, w = grey.shape
for (x, y, fw, fh) in finder.detectMultiScale(grey, scaleFactor=1.1, minNeighbors=6, minSize=(24, 24)):
    px, py = int(fw * 0.15), int(fh * 0.2)
    x0, y0 = max(0, x - px), max(0, y - py)
    x1, y1 = min(w, x + fw + px), min(h, y + fh + py)
    print("face\t%d\t%d\t%d\t%d\t" % (x0, y0, x1 - x0, y1 - y0))
PY
}

# studio_blur_save <picture> <out> <x,y,w,h>...: the copy, with each part replaced by the same pixels of
# studio_hidden. The picture itself is never changed.
studio_blur_save() {
  local f=$1 out=$2 im hidden box x y w h args=() tmp; shift 2
  im=$(studio_im); [[ -n "$im" ]] || return 1
  mkdir -p "$studio_cache"
  hidden="$studio_cache/.hidden-$$.png"
  studio_hidden "$f" "$hidden" || { rm -f "$hidden"; return 1; }
  for box in "$@"; do
    IFS=, read -r x y w h <<< "$box"
    args+=( '(' "$hidden" -crop "${w}x${h}+${x}+${y}" +repage ')' -geometry "+${x}+${y}" -composite )
  done
  tmp="${out%/*}/.${out##*/}.part.png"
  if "$im" "${f}[0]" -auto-orient ${args[@]+"${args[@]}"} "$tmp" 2>/dev/null && [[ -s "$tmp" ]] && [[ ! -e "$out" ]]; then
    mv "$tmp" "$out"; rm -f "$hidden"; return 0
  fi
  rm -f "$tmp" "$hidden"
  return 1
}

# studio_box <text>: true when it is a part to hide, "x,y,w,h" in whole pixels, each at least one wide.
studio_box() { [[ "$1" =~ ^[0-9]+,[0-9]+,[1-9][0-9]*,[1-9][0-9]*$ ]]; }

# --- Copying ---

# studio_uri <path>: as a file:// link, with what a link cannot hold written as %XX.
studio_uri() {
  LC_ALL=C awk -v s="$1" 'BEGIN {
    for (i = 0; i < 256; i++) ord[sprintf("%c", i)] = i
    o = "file://"
    for (i = 1; i <= length(s); i++) { c = substr(s, i, 1); if (c ~ /[A-Za-z0-9\/._~-]/) o = o c; else o = o sprintf("%%%02X", ord[c]) }
    print o }'
}

# studio_mime <picture>: its type for the clipboard.
studio_mime() {
  case "$(studio_lower "$1")" in
    *.png) echo image/png ;; *.jpg | *.jpeg) echo image/jpeg ;; *.webp) echo image/webp ;;
    *.mp4) echo video/mp4 ;; *.mkv) echo video/x-matroska ;; *.webm) echo video/webm ;; *.mov) echo video/quicktime ;;
  esac
}

# studio_newest_shot: the newest picture in Screenshots that is no marked-up or blurred copy.
studio_newest_shot() {
  local f newest=""
  for f in "$(capture_shots)"/*; do
    [[ -f "$f" && "$(studio_kind_of "$f")" == picture ]] || continue
    case "$f" in *" marked."* | *" (blurred"*) continue ;; esac
    if [[ -z "$newest" || "$f" -nt "$newest" ]]; then newest=$f; fi
  done
  [[ -z "$newest" ]] || printf '%s\n' "$newest"
}
