#!/usr/bin/env bash
# Signing a PDF (takumi pdf sign): your signature, kept for next time, drawn in the shell or typed, and stamped on a
# page. Sourced, not run; bash 3.2 (the tests use fakes on macOS). See docs/documents.md.
#
# The PDF is read and written with pikepdf (https://pikepdf.readthedocs.io/), qpdf's library for Python, and the
# picture of the signature with Pillow (https://pillow.readthedocs.io/): the signature goes onto the page as one
# picture with its own transparency, over what is there, and nothing else on the page is touched.

pdf_signature="$HOME/.local/share/takumi/signature.png"   # yours: drawn or typed once, used until you make another
pdf_packages="python-pikepdf python-pillow"
pdf_ink="#1f2a44"                                          # a dark blue-black, as a pen leaves on paper

# True when Python can read and write PDFs here.
pdf_ready() { python3 -c 'import pikepdf, PIL' >/dev/null 2>&1; }

# pdf_pages <file>: how many pages it has. Returns 4 when it is locked with a password, 1 when it is no PDF.
pdf_pages() { pdf_python pages "$1"; }

# pdf_stamp <in> <out> <signature.png> <page: a number or "last"> <corner: bottom-right|bottom-left|top-right|top-left>
# [size: signature|stamp]: the signature on that page, as the page is seen (a turned page included), in the corner, a
# little in from the edge, about 6 cm wide at most; a stamp (a drawing from Sketch) up to 9 cm wide and 7 cm tall. Writes <out> only; returns 4 when the PDF is locked with a password, 5 when there
# is no such page, 1 otherwise.
pdf_stamp() { pdf_python stamp "$@"; }

pdf_python() {
  python3 - "$@" <<'PY'
import sys

def fail(code):
    sys.exit(code)

try:
    import pikepdf
    from PIL import Image
except ImportError:
    fail(3)

mode, src = sys.argv[1], sys.argv[2]
try:
    pdf = pikepdf.open(src)
except pikepdf.PasswordError:
    fail(4)
except Exception:
    fail(1)

if mode == "pages":
    print(len(pdf.pages))
    sys.exit(0)

out, png, which, corner = sys.argv[3:7]
stamp = len(sys.argv) > 7 and sys.argv[7] == "stamp"
count = len(pdf.pages)
index = count - 1 if which == "last" else int(which) - 1
if not 0 <= index < count:
    fail(5)
page = pdf.pages[index]

def inherited(key):
    o = page.obj
    for _ in range(64):
        if o is None:
            return None
        if key in o:
            return o[key]
        o = o.get("/Parent")
    return None

box = inherited("/CropBox") or inherited("/MediaBox")
xs, ys = sorted([float(box[0]), float(box[2])]), sorted([float(box[1]), float(box[3])])
x0, x1, y0, y1 = xs[0], xs[1], ys[0], ys[1]
turn = int(inherited("/Rotate") or 0) % 360
# The page as it is seen: a page turned a quarter shows its height across.
W, H = (x1 - x0, y1 - y0) if turn in (0, 180) else (y1 - y0, x1 - x0)

im = Image.open(png).convert("RGBA")
iw, ih = im.size
most_w, most_h = (255.0, 200.0) if stamp else (170.0, 64.0)   # 170 pt is 6 cm
w = min(W * (0.45 if stamp else 0.32), most_w)
h = w * ih / iw
if h > min(most_h, H * 0.4):
    h = min(most_h, H * 0.4)
    w = h * iw / ih
m = min(36.0, W * 0.06, H * 0.06)  # half an inch in from the edges, less on a small page
u0 = W - m - w if "right" in corner else m
v0 = H - m - h if "top" in corner else m

# From the picture's unit square to the page as seen, then back through the page's turn to its own coordinates.
if turn == 0:
    cm = (w, 0, 0, h, x0 + u0, y0 + v0)
elif turn == 90:
    cm = (0, w, -h, 0, x1 - v0, y0 + u0)
elif turn == 180:
    cm = (-w, 0, 0, -h, x1 - u0, y1 - v0)
else:
    cm = (0, -w, h, 0, x0 + v0, y1 - u0)

alpha = pikepdf.Stream(pdf, im.getchannel("A").tobytes())
alpha.Type, alpha.Subtype = pikepdf.Name.XObject, pikepdf.Name.Image
alpha.Width, alpha.Height = iw, ih
alpha.ColorSpace, alpha.BitsPerComponent = pikepdf.Name.DeviceGray, 8
picture = pikepdf.Stream(pdf, im.convert("RGB").tobytes())
picture.Type, picture.Subtype = pikepdf.Name.XObject, pikepdf.Name.Image
picture.Width, picture.Height = iw, ih
picture.ColorSpace, picture.BitsPerComponent = pikepdf.Name.DeviceRGB, 8
picture.SMask = alpha
name = page.add_resource(picture, pikepdf.Name.XObject, prefix="TakumiSignature")

# What was on the page is wrapped in its own q ... Q, so nothing it leaves behind moves the signature.
page.contents_add(pikepdf.Stream(pdf, b"q\n"), prepend=True)
draw = "Q\nq %.4f %.4f %.4f %.4f %.4f %.4f cm %s Do Q\n" % (cm + (str(name),))
page.contents_add(pikepdf.Stream(pdf, draw.encode()))
pdf.save(out)
PY
}

# pdf_typed <name> <out.png>: a typed signature: the name in an italic serif, in ink, on nothing.
pdf_typed() {
  local font
  command -v magick >/dev/null || return 3
  font=$(fc-match -f '%{file}' 'serif:style=Italic' 2>/dev/null || true)
  magick -background none -fill "$pdf_ink" ${font:+-font "$font"} -pointsize 160 label:"$1" -trim +repage "$2" 2>/dev/null && [[ -s "$2" ]]
}

# pdf_draw <out.png>: the shell's signature pad (shell/Core/SignaturePad.qml) on the screen in front; waits until it
# is used or put away. Returns 0 drawn (the picture at <out.png>, cut to the ink), 1 put away, 2 no pad to draw on.
pdf_draw() {
  local out=$1 said output n
  output=$(niri msg -j focused-output 2>/dev/null | jq -r '.name // empty' 2>/dev/null || true)
  rm -f "$out"
  said=$(qs -c takumi ipc --any-display call signature draw "$out" "${output:-}" 2>/dev/null) || return 2
  [[ "$said" == *true* ]] || return 2
  n=0
  while (( n < 3000 )); do   # ten minutes
    said=$(qs -c takumi ipc --any-display call signature progress 2>/dev/null) || return 2
    case "$said" in
      *done*) break ;;
      *cancelled*) return 1 ;;
      *drawing*) ;;
      *) return 2 ;;
    esac
    sleep 0.2; n=$((n + 1))
  done
  [[ -s "$out" ]] || return 2
  if command -v magick >/dev/null; then magick "$out" -trim +repage "$out" 2>/dev/null || true; fi
  return 0
}

# pdf_corner <words>: a corner from how people say it: anything with "top" is at the top, "left" on the left.
pdf_corner() {
  local l v=bottom h=right
  l=$(printf '%s' "$1" | tr '[:upper:]' '[:lower:]')
  [[ "$l" == *top* || "$l" == *upper* ]] && v=top
  [[ "$l" == *left* ]] && h=left
  printf '%s-%s\n' "$v" "$h"
}
# pdf_corner_words <corner>: "bottom right".
pdf_corner_words() { printf '%s\n' "${1/-/ }"; }
