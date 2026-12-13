#!/usr/bin/env bash
# Sketch (takumi sketch, shell/apps/sketch.qml): where sketches live, and their picture drawn from their parts.
# Sourced, not run; bash 3.2 (the tests use fakes on macOS). See docs/sketch.md.
#
# A sketch is <name>.json (its parts, so it reopens editable) and <name>.png beside it, in ~/Pictures/Sketches, with
# the pictures pasted into it in "<name> pictures/" beside them, named from the .json's folder so a sketch moved with
# its pictures stays whole. The window writes the .json; the picture is drawn here with Pillow
# (https://pillow.readthedocs.io/), the parts drawn as shell/apps/Sketch/Ink.js draws them on the canvas: a change to
# how a part looks there is made here too. The paper's guides are never drawn: the picture is the ink.

sketch_dir="$HOME/Pictures/Sketches"
sketch_run="${XDG_RUNTIME_DIR:-$HOME/.cache}/takumi-sketch"     # the drawing handed to takumi pdf stamp
sketch_stamp="$sketch_run/stamp.png"
sketch_parts_type="application/x-takumi-sketch"     # Sketch's own parts on the clipboard, to paste into a sketch
sketch_picture_most=3000                           # a picture larger than this many pixels a side is kept this large

# sketch_is <file>: a sketch's .json.
sketch_is() { [[ -f "$1" ]] && jq -e '.takumi == "sketch" and (.items | type) == "array"' "$1" >/dev/null 2>&1; }
# sketch_count <json>: how many parts it has.
sketch_count() { jq -r '.items | length' "$1" 2>/dev/null || echo 0; }
# sketch_json <file>: the .json of a sketch named by its .json or its .png; fails when it is no sketch.
sketch_json() {
  local f=$1
  case "$f" in /*) ;; *) f="$PWD/$f" ;; esac
  [[ "$f" == *.png ]] && f="${f%.png}.json"
  sketch_is "$f" || return 1
  printf '%s\n' "$f"
}
# sketch_place <file>: a .json a sketch may be kept in: in your home folder, and a sketch already or nothing yet.
# Prints it in full.
sketch_place() {
  local f=$1
  case "$f" in /*) ;; *) f="$PWD/$f" ;; esac
  case "$f" in "$HOME"/*.json) ;; *) return 1 ;; esac
  [[ ! -e "$f" ]] || sketch_is "$f" || return 1
  printf '%s\n' "$f"
}
# sketch_name <json>: what it is called in words: "Sketch 2026-12-08 14.02.31".
sketch_name() { local b; b=$(basename "$1" .json); printf 'Sketch %s\n' "$b"; }

# sketch_font: Inter's file, for words in a sketch; empty when fontconfig has none.
sketch_font() { fc-match -f '%{file}' 'Inter:weight=500' 2>/dev/null || true; }

# sketch_render <json> <out.png|out.pdf> [transparent: yes|no] [scale]: the sketch drawn, cut to its ink with a margin;
# on white paper unless transparent. Twice its size by default, so it prints sharp. Returns 3 when nothing is drawn
# or Pillow is missing (4), 1 when it could not be drawn. Writes <out> only when it succeeds.
sketch_render() {
  local json=$1 out=$2 clear=${3:-no} scale=${4:-2} tmp rc=0
  tmp="$(dirname "$out")/.$(basename "$out").part"
  python3 -I - "$json" "$tmp" "$clear" "$scale" "$(sketch_font)" "${out##*.}" <<'PY' || rc=$?
import sys, json, math

try:
    from PIL import Image, ImageDraw, ImageFont
except ImportError:
    sys.exit(4)

import os
src, out, clear, scale, font_file, kind = sys.argv[1:7]
clear, scale = clear == "yes", float(scale)
try:
    items = json.load(open(src)).get("items") or []
except Exception:
    sys.exit(1)
here = os.path.dirname(os.path.abspath(src))
if not items:
    sys.exit(3)

ALPHA = 0.32                    # Ink.js highlighterAlpha
BARB = 0.5                      # Ink.js barbAngle

def width_at(it, p):
    if len(p) < 3:
        return it["width"]
    return it["width"] * (0.35 + 0.95 * max(0.0, min(1.0, p[2])))

def barbs(it):
    (ax, ay), (bx, by) = it["from"], it["to"]
    l = max(10, it["width"] * 4.5, min(math.hypot(bx - ax, by - ay) * 0.25, 22))
    t = math.atan2(by - ay, bx - ax)
    return [(bx - l * math.cos(t - BARB), by - l * math.sin(t - BARB)), (bx - l * math.cos(t + BARB), by - l * math.sin(t + BARB))]

def font(size):
    try:
        return ImageFont.truetype(font_file, size) if font_file else ImageFont.load_default(size)
    except Exception:
        try:
            return ImageFont.load_default(size)
        except Exception:
            return ImageFont.load_default()

def line_height(it):
    return it["size"] * 1.25

# The box round the ink, as Ink.js bounds() finds it.
x0 = y0 = math.inf
x1 = y1 = -math.inf
def take(x, y, r):
    global x0, y0, x1, y1
    x0, y0, x1, y1 = min(x0, x - r), min(y0, y - r), max(x1, x + r), max(y1, y + r)
for it in items:
    if it.get("kind") == "image":
        take(*it["at"], 0); take(it["at"][0] + it["size"][0], it["at"][1] + it["size"][1], 0)
    elif "points" in it:
        for p in it["points"]:
            take(p[0], p[1], width_at(it, p) / 2)
    elif "from" in it:
        take(*it["from"], it["width"]); take(*it["to"], it["width"] * 4)
    elif "at" in it:
        lines = it["text"].split("\n")
        width = max(map(len, lines)) * it["size"] * 0.56
        take(*it["at"], 0); take(it["at"][0] + width, it["at"][1] + len(lines) * line_height(it), 0)
if x0 == math.inf:
    sys.exit(3)

margin = 4 if clear else 24
ox, oy = x0 - margin, y0 - margin
W, H = x1 - x0 + 2 * margin, y1 - y0 + 2 * margin
# Drawn larger, then made smaller: Pillow draws no soft edges of its own. Never past 8000 pixels a side.
sup = 3
k = min(scale * sup, 8000 / max(W, H))
scale = k / sup
size = (max(1, round(W * k)), max(1, round(H * k)))

def xy(p):
    return ((p[0] - ox) * k, (p[1] - oy) * k)

def rgba(hexc, a=1.0):
    h = hexc.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), round(255 * a))

def curve(pts):
    """The smoothed line through the points, as Ink.js tracePath() draws it, as (point, at) pairs."""
    if len(pts) == 1:
        return [(pts[0], pts[0])]
    out = [(pts[0][:2], pts[0])]
    start = pts[0][:2]
    for i in range(1, len(pts) - 1):
        c = pts[i]
        end = ((pts[i][0] + pts[i + 1][0]) / 2, (pts[i][1] + pts[i + 1][1]) / 2)
        n = max(2, int(math.hypot(end[0] - start[0], end[1] - start[1]) * k / 6))
        for s in range(1, n + 1):
            t = s / n
            out.append((((1 - t) ** 2 * start[0] + 2 * (1 - t) * t * c[0] + t * t * end[0],
                         (1 - t) ** 2 * start[1] + 2 * (1 - t) * t * c[1] + t * t * end[1]), c))
        start = end
    out.append((pts[-1][:2], pts[-1]))
    return out

def stroke_line(draw, pts, fill, widths):
    """Round-ended pieces, each its own width."""
    for i, (p, w) in enumerate(zip(pts, widths)):
        r = w * k / 2
        x, y = xy(p)
        draw.ellipse((x - r, y - r, x + r, y + r), fill=fill)
        if i:
            draw.line([xy(pts[i - 1]), (x, y)], fill=fill, width=max(1, round(w * k)))

def picture(base, it):
    """A picture, at its place and size, under all the ink; one whose file is gone is left out, as the window does."""
    path = it["src"] if it["src"].startswith("/") else os.path.join(here, it["src"])
    try:
        im = Image.open(path).convert("RGBA")
    except Exception:
        return
    (x, y), (w, h) = xy(it["at"]), (it["size"][0] * k, it["size"][1] * k)
    w, h = max(1, round(w)), max(1, round(h))
    layer = Image.new("RGBA", base.size, (0, 0, 0, 0))
    layer.paste(im.resize((w, h), Image.LANCZOS), (round(x), round(y)))
    base.alpha_composite(layer)

def paint(base, it):
    kind = it["kind"]
    if kind == "image":
        picture(base, it)
        return
    color = it["color"]
    if kind == "highlighter":
        # Its own layer, so where it crosses itself is no darker, then laid on see-through.
        mask = Image.new("L", base.size, 0)
        d = ImageDraw.Draw(mask)
        c = curve(it["points"])
        stroke_line(d, [p for p, _ in c], 255, [it["width"]] * len(c))
        ink = Image.new("RGBA", base.size, rgba(color))
        ink.putalpha(mask.point(lambda v: round(v * ALPHA)))
        base.alpha_composite(ink)
        return
    d = ImageDraw.Draw(base)
    fill = rgba(color)
    if kind == "pen":
        c = curve(it["points"])
        stroke_line(d, [p for p, _ in c], fill, [width_at(it, at) for _, at in c])
    elif kind in ("line", "arrow"):
        lines = [[it["from"], it["to"]]]
        if kind == "arrow":
            b = barbs(it)
            lines += [[b[0], it["to"]], [b[1], it["to"]]]
        for a, z in lines:
            stroke_line(d, [a, z], fill, [it["width"]] * 2)
    elif kind == "rect":
        (ax, ay), (bx, by) = it["from"], it["to"]
        c = [(ax, ay), (bx, ay), (bx, by), (ax, by), (ax, ay)]
        for i in range(4):
            stroke_line(d, [c[i], c[i + 1]], fill, [it["width"]] * 2)
    elif kind == "ellipse":
        (ax, ay), (bx, by) = it["from"], it["to"]
        (px, py), (qx, qy) = xy((min(ax, bx), min(ay, by))), xy((max(ax, bx), max(ay, by)))
        w = it["width"] * k
        d.ellipse((px - w / 2, py - w / 2, qx + w / 2, qy + w / 2), outline=fill, width=max(1, round(w)))
    elif kind == "text":
        face = font(max(1, round(it["size"] * k)))
        x, y = it["at"]
        for i, line in enumerate(it["text"].split("\n")):
            d.text(xy((x, y + i * line_height(it))), line, fill=fill, font=face, anchor="la")

big = Image.new("RGBA", (size[0] * 1, size[1] * 1), (0, 0, 0, 0) if clear else (255, 255, 255, 255))
# As Ink.js layers(): pictures, then highlighters, then the rest of the ink in the order it was drawn.
layers = [i for i in items if i.get("kind") == "image"] + [i for i in items if i.get("kind") == "highlighter"] \
    + [i for i in items if i.get("kind") not in ("image", "highlighter")]
for it in layers:
    try:
        paint(big, it)
    except Exception:
        sys.exit(1)
small = big.resize((max(1, round(size[0] / sup)), max(1, round(size[1] / sup))), Image.LANCZOS)
try:
    if kind == "pdf":
        # A page the sketch's own size: one of its units is a point.
        small.convert("RGB").save(out, "PDF", resolution=72 * scale)
    else:
        small.save(out, "PNG")
except Exception:
    sys.exit(1)
PY
  if (( rc == 0 )) && [[ -s "$tmp" ]]; then mv -f "$tmp" "$out"; return 0; fi
  rm -f "$tmp"
  (( rc == 0 )) && rc=1
  return "$rc"
}

# sketch_png <json>: the picture beside it, drawn again when the parts are newer. Prints its path.
sketch_png() {
  local png="${1%.json}.png" rc=0
  if [[ ! -s "$png" || "$1" -nt "$png" ]]; then sketch_render "$1" "$png" || rc=$?; fi
  (( rc == 0 )) || return "$rc"
  printf '%s\n' "$png"
}

# sketch_said <code>: what a failed drawing means, in words.
sketch_said() {
  case "$1" in
    3) echo "Nothing is drawn yet" ;;
    4) echo "Drawing the picture needs python-pillow" ;;
    *) echo "The sketch could not be drawn as a picture" ;;
  esac
}

# sketch_picture <json> <file>: a picture copied in beside the sketch, into "<name> pictures/", as the next number;
# turned upright when its camera says so, kept as PNG unless it is a JPEG, and never more than
# $sketch_picture_most pixels a side. Prints "picture TAB <its name from the sketch's folder> TAB <width> TAB
# <height>". Returns 3 when it is no picture, 4 without Pillow, 1 when it could not be written.
sketch_picture() {
  local json=$1 file=$2 dir rc=0 out
  dir="${json%.json} pictures"
  mkdir -p "$dir" || return 1
  out=$(python3 -I - "$file" "$dir" "$sketch_picture_most" <<'PY'
import sys, os, shutil
try:
    from PIL import Image, ImageOps
except ImportError:
    sys.exit(4)
src, folder, most = sys.argv[1], sys.argv[2], int(sys.argv[3])
try:
    im = Image.open(src)
    im.load()
except Exception:
    sys.exit(3)
fmt, frames = im.format, getattr(im, "n_frames", 1)
upright = im.getexif().get(0x0112, 1) in (1, None)    # the camera's turn: 1 is none
if not upright:
    im = ImageOps.exif_transpose(im)
ext = "jpg" if fmt == "JPEG" else "png"
n = 1
while os.path.exists(os.path.join(folder, "%d.%s" % (n, ext))):
    n += 1
dest = os.path.join(folder, "%d.%s" % (n, ext))
big = max(im.size) > most
try:
    if fmt in ("PNG", "JPEG") and upright and not big and frames == 1:
        shutil.copyfile(src, dest)
    else:
        if big:
            im.thumbnail((most, most), Image.LANCZOS)
        if ext == "jpg":
            im.convert("RGB").save(dest, "JPEG", quality=92)
        else:
            (im if im.mode in ("RGB", "RGBA", "L", "LA", "P") else im.convert("RGBA")).save(dest, "PNG")
except Exception:
    sys.exit(1)
print("%s/%s\t%d\t%d" % (os.path.basename(folder), os.path.basename(dest), im.size[0], im.size[1]))
PY
  ) || rc=$?
  (( rc == 0 )) || return "$rc"
  printf 'picture\t%s\n' "$out"
}

# sketch_paste_parts <json> <parts file>: Sketch's own parts, from the clipboard, made this sketch's: a picture in
# them that lives beside another sketch is copied in beside this one. Prints "parts TAB <the parts, as JSON>".
sketch_paste_parts() {
  local json=$1 parts=$2 here src line map='{}' rc
  here=$(dirname "$json")
  jq -e '.takumi == "sketch-parts" and (.items | type) == "array" and (.items | length) > 0' "$parts" >/dev/null 2>&1 || return 3
  while IFS= read -r src; do
    [[ -n "$src" ]] || continue
    if [[ "$src" == "${json%.json} pictures/"* ]]; then line=${src#"$here/"}
    elif [[ -f "$src" ]]; then
      rc=0; line=$(sketch_picture "$json" "$src") || rc=$?
      (( rc == 0 )) || return "$rc"
      line=$(cut -f 2 <<< "$line")
    else continue
    fi
    map=$(jq -c --arg k "$src" --arg v "$line" '. + { ($k): $v }' <<< "$map")
  done < <(jq -r '[.items[] | select(.kind == "image") | .src | select(startswith("/"))] | unique | .[]' "$parts")
  printf 'parts\t%s\n' "$(jq -c --argjson m "$map" '.items | map(if .kind == "image" and ($m[.src] // null) != null then .src = $m[.src] else . end)' "$parts")"
}

# sketch_paste <json>: what the clipboard holds, made part of the sketch: Sketch's own parts, a picture, or picture
# files copied in Files. Prints a line for each, as sketch_picture and sketch_paste_parts do. Returns 3 when it holds
# none of them, 1 without wl-clipboard.
sketch_paste() {
  local json=$1 types t tmp u found=no rc=0
  command -v wl-paste >/dev/null || return 1
  types=$(wl-paste --list-types 2>/dev/null || true)
  mkdir -p "$sketch_run"
  tmp="$sketch_run/pasted"
  if grep -qx "$sketch_parts_type" <<< "$types"; then
    wl-paste --no-newline --type "$sketch_parts_type" > "$tmp" 2>/dev/null || return 1
    sketch_paste_parts "$json" "$tmp" || rc=$?
    rm -f "$tmp"
    return "$rc"
  fi
  for t in image/png image/jpeg image/webp image/gif image/bmp image/tiff; do
    grep -qx "$t" <<< "$types" || continue
    wl-paste --type "$t" > "$tmp" 2>/dev/null || return 1
    sketch_picture "$json" "$tmp" || rc=$?
    rm -f "$tmp"
    return "$rc"
  done
  if grep -qx 'text/uri-list' <<< "$types"; then
    while IFS= read -r u; do
      case "$u" in file://*) ;; *) continue ;; esac
      u=${u#file://}; u=${u#localhost}
      u=$(printf '%b' "$(printf '%s' "$u" | sed 's/%\([0-9A-Fa-f][0-9A-Fa-f]\)/\\x\1/g')")
      [[ -f "$u" ]] || continue
      sketch_picture "$json" "$u" && found=yes
    done <<< "$(wl-paste --no-newline --type text/uri-list 2>/dev/null | tr -d '\r')"
    [[ $found == yes ]] && return 0
  fi
  return 3
}

# sketch_mtime <file>: when it last changed, in seconds (GNU stat, else BSD's).
sketch_mtime() { stat -c %Y "$1" 2>/dev/null || stat -f %m "$1" 2>/dev/null || echo 0; }

# sketch_list [limit]: the sketches with something in them, the last changed first: <json> TAB <png> TAB <changed> TAB <parts>.
sketch_list() {
  local limit=${1:-12} f c
  mkdir -p "$sketch_dir"
  for f in "$sketch_dir"/*.json; do
    [[ -f "$f" ]] || continue
    sketch_is "$f" || continue
    c=$(sketch_count "$f")
    (( c > 0 )) || continue
    printf '%s\t%s\t%s\t%s\n' "$(sketch_mtime "$f")" "$f" "${f%.json}.png" "$c"
  done | sort -t "$(printf '\t')" -k1,1nr | head -n "$limit" | awk -F '\t' 'BEGIN { OFS = "\t" } { print $2, $3, $1, $4 }'
}

# sketch_newest: the sketch last changed, or nothing.
sketch_newest() { sketch_list 1 | cut -f 1; }
