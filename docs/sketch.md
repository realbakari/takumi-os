# Sketch

A small canvas for a quick note, a diagram or a signature, drawn with a pen,
a finger or the mouse, each treated the same. "sketch", "draw", "whiteboard",
"note" or "signature" in the Palette opens it (its entry's keywords,
`default/applications/takumi-sketch.desktop`).

## The window

`shell/apps/sketch.qml` and `shell/apps/Sketch/`, a Quickshell window of its
own titled "Sketch", started by `takumi sketch open`. The paper fills it:
white whatever the theme, as the page a sketch ends up on, with faint dots
that move as the paper moves. Three small capsules float at the top, in the
theme's surface:

- **New** and **Recent** on the left. Recent opens a strip of the sketches in
  `~/Pictures/Sketches`, the last changed first; one opens where you left
  it, every part still editable.
- **The tools** in the middle: Pen (P), Highlighter (H), Eraser (E), Shapes
  (S), Words (T); four inks (1 to 4): black, and the theme's blue, green and
  violet deepened until they read on white paper; Undo (Super+Z) and Redo
  (Super+Shift+Z or Super+Y). A tool's name and key come under it after half
  a second's hover, and its neighbours' at once while one is showing.
- **Use it** on the right: Copy as image (Super+C), Save as PNG… (Super+S),
  Save as PDF… (Super+Shift+S), Send to phone, Share nearby, Put into a PDF…,
  Make this my signature.

Keys are said as Takumi's keys; the window hears Ctrl, as every app does
([harmony-keys.md](harmony-keys.md)). Super+N starts a new sketch and Super+W
closes the window, keeping the sketch.

With nothing drawn, the middle of the paper says what it is for. What a verb
did is said under Use it for a few seconds, red only when it failed. The
zoom, when it is not 100%, sits at the bottom left; pressing it shows the
whole sketch.

### Drawing

- **Pen**: a pen's pressure thins and thickens the line (Qt's `PointHandler`,
  [docs](https://doc.qt.io/qt-6/qml-qtquick-pointhandler.html)); a mouse and
  a finger draw an even line. Points are pulled a little towards the last
  one as they come and a curve is drawn through them, so a shaking hand
  draws a calm line.
- **Hold still** for about half a second at the end of a pen stroke and it
  straightens into what it meant: a line (level, upright or diagonal when it
  is within 5° of one), an arrow (a line ending in a hook back), a rectangle
  or an ellipse (a closed stroke, whichever its points lie closer to; nearly
  as tall as wide, a square or a circle). A line or an arrow keeps following
  the pen to its end until it lifts. A highlighter held still becomes
  straight.
- **Shapes** always gives the nearest of the four when the stroke lifts.
- **Highlighter**: wide and see-through, drawn under all the ink so writing
  stays crisp over it. With black in hand it is the theme's yellow.
- **Eraser**: takes away each part it touches, whole; one stroke of it is one
  undo. A pen's other end erases whatever the tool.
- **Words**: press where they go and type; Enter or a press elsewhere keeps
  them, Esc lets them go. Pressing words already there writes them again;
  emptied, they are taken away.
- **The paper**: two fingers, the touchpad's two-finger scroll, Space and
  drag, or the middle button move it; a pinch or Ctrl and the wheel (Ctrl+=
  and Ctrl+−) bring it closer, from 20% to 500%. Ctrl+0 shows the whole
  sketch, at 100% when it fits. A stroke a first finger began is let go when
  a second finger lands.

Nothing moves for a key or a tool change: they are pressed many times a
minute. Use it and Recent grow from their buttons in about 170 ms and fade
quicker; with reduce motion they only fade.

### How it is drawn

Three canvases: the dots; the ink, drawn again when the sketch changes or
every 70 ms while the paper moves (and slid and scaled in between); and the
wet ink, the stroke being drawn, alone. `shell/apps/Sketch/Ink.js` holds the
parts, how each is drawn, the straightening and what the eraser touches;
`lib/sketch.sh` draws the same parts with
[Pillow](https://pillow.readthedocs.io/) for the picture, so a change to how
a part looks is made in both.

## Where sketches live

```
~/Pictures/Sketches/<date time>.json   the parts, so it opens again editable
~/Pictures/Sketches/<date time>.png    its picture, on white, cut to the ink, twice its size
$XDG_RUNTIME_DIR/takumi-sketch/stamp.png   the ink alone, handed to takumi pdf stamp
~/.local/share/takumi/signature.png    your signature, when you make a sketch it (docs/documents.md)
```

A sketch is named when its first line is drawn, written a second after the
last change, and its picture drawn beside it then. An emptied sketch keeps
no picture and leaves the recent strip. Closing the window keeps it first.

The `.json`:

```json
{ "takumi": "sketch", "version": 1, "items": [
  { "kind": "pen", "color": "#14161b", "width": 3, "points": [[x, y, pressure], …] },
  { "kind": "highlighter", "color": "#ffd166", "width": 16, "points": [[x, y], …] },
  { "kind": "line" | "arrow" | "rect" | "ellipse", "color": "…", "width": 2.5, "from": [x, y], "to": [x, y] },
  { "kind": "text", "color": "…", "size": 20, "at": [x, y], "text": "Plan A" } ] }
```

in the sketch's own units, a pixel at 100%; a pen without pressure leaves the
third number out. The ink keeps the colour it was drawn in: a new theme does
not recolour old sketches.

## Using it

- **Copy as image**: its picture on white paper, so it reads in a dark chat
  too (`wl-copy --type image/png`).
- **Save as PNG or PDF**: the file chooser, starting in Pictures with its
  name; a PDF is one page the sketch's size. Without a chooser it goes in
  Pictures, never over a file. Only into your home folder.
- **Send to phone** and **Share nearby**: its picture, through
  `takumi phone send` and `takumi share` ([sharing.md](sharing.md)).
- **Put into a PDF**: its ink alone is handed to `takumi pdf stamp` and the
  Core opens on "Put a drawing into a PDF" for one Enter; then it is signing's
  conversation, with the drawing in place of the signature
  ([documents.md](documents.md#a-drawing-instead-of-the-signature)).
- **Make this my signature**: its ink alone, twice its size, becomes
  `~/.local/share/takumi/signature.png`. A signature you already have is
  asked about first, in Use it: the question in amber, and only "Replace my
  signature" in red, since the old one cannot be brought back.

## Commands

```
takumi sketch open [sketch.json|sketch.png]            the window, on a sketch (hidden)
takumi sketch list [--limit <n>]                       the sketches, the last changed first (hidden)
takumi sketch render <sketch.json> [out.png|out.pdf] [--transparent] [--scale <1-4>]
takumi sketch copy <sketch.json>
takumi sketch save <sketch.json> png|pdf [out]
takumi sketch send <sketch.json> phone|nearby
takumi sketch stamp <sketch.json>                      into a PDF, through the Core
takumi sketch signature <sketch.json> [--replace]
takumi pdf stamp [picture.png] [file.pdf] [--page …] [--corner …]
```

All of `takumi sketch` is hidden from the Palette and Intent: the window is
the way in. Exit status: 0 done · 1 it could not be done · 2 usage, no such
sketch, or a place outside your home folder · 3 nothing drawn, nothing
chosen, or python-pillow missing · 4 (signature) you have one already.

## Not yet

- Selecting a part to move it, and a line's thickness of your own.
- Pages, layers, or a picture to draw over (Capture Studio's Mark up draws
  over a screenshot).
- Text over several lines.

## Testing

`test/sketch` runs the commands against a fake clipboard, chooser, shell and
`takumi phone send` / `takumi share`; where Python has Pillow it also draws
real pictures and PDFs and looks at their pixels (the size cut to the ink,
white paper or none, the highlighter under the pen). `test/sketch.js` runs
`Ink.js` under node: shapes straightened, scribbles left alone, the eraser's
reach, pressure, a shaking hand, and the order things are drawn in.
`test/pdf` covers `--stamp` and `takumi pdf stamp`.

Check on a running Takumi: the window's look in a light and a dark theme;
pressure with a pen tablet, the eraser end, and hover; a touchscreen's one
finger drawing and two fingers moving and zooming; a touchpad pinch (it
needs niri to pass pointer gestures on).
