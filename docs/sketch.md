# Sketch

A small canvas for a quick note, a diagram or a signature, drawn with a pen,
a finger or the mouse, each treated the same. "sketch", "draw", "whiteboard",
"note" or "signature" in the Palette opens it (its entry's keywords,
`default/applications/takumi-sketch.desktop`).

## The window

`shell/apps/sketch.qml` and `shell/apps/Sketch/`, a Quickshell window of its
own titled "Sketch", started by `takumi sketch open`. The paper fills it:
white whatever the theme, as the page a sketch ends up on, plain or with
faint dots, squares or lines that move as the paper moves. Three small
bars float at the top, in the theme's surface, with a row's corner
(`Style.rowRadius`; capsules are the Core's alone), each tool inside with the
corner that leaves (`Sizes.toolRadius`), and Use it, the zoom and what a verb
said with a text button's (`Style.buttonRadius`):

- **New**, **Recent** and **Paper** on the left. Recent opens a strip of the
  sketches in `~/Pictures/Sketches`, the last changed first; one opens where
  you left it, every part still editable. Paper opens a short menu: Plain,
  Dots, Squares, Ruled (see [The paper](#the-paper)).
- **The tools** in the middle: Choose and move (V), Pen (P), Highlighter (H),
  Eraser (E), Shapes (S), Words (T); four inks (1 to 4): black, and the
  theme's blue, green and violet deepened until they read on white paper,
  each a dot of its ink on a rim of white paper, so black reads as black ink
  on a dark surface too; the width ([ and ]); Undo (Super+Z) and Redo
  (Super+Shift+Z or Super+Y). A tool's name and key come under it after half
  a second's hover, and its neighbours' at once while one is showing.
- **Use it** on the right: Copy as image (Super+C), Save as PNG… (Super+S),
  Save as PDF… (Super+Shift+S), Send to phone, Share nearby, Put into a PDF…,
  Make this my signature. In a window too short for all of them, the menu
  stops above the window's edge and its verbs scroll inside it.

In a window too narrow for all three on one row, the tools take a row of
their own under New and Use it, and what a verb said, Recent, Paper and Use
it open under that row, so nothing covers Undo and Redo. The window is never
narrower than the tools themselves (Quickshell's `FloatingWindow`
`minimumSize`, [docs](https://quickshell.org/docs/v0.2.1/types/Quickshell/FloatingWindow/)).

Keys are said as Takumi's keys; the window hears Ctrl, as every app does
([harmony-keys.md](harmony-keys.md)), and the copy and paste keys Harmony
sends for Super+C and Super+V. Super+N starts a new sketch and Super+W closes
the window, keeping the sketch.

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
- **Words**: press where they go and type. Shift+Enter starts a new line
  in the same part. Enter or a press elsewhere keeps
  them, Esc lets them go. Pressing words already there writes them again;
  emptied, they are taken away. Words being written are kept first, in the
  sketch they were written on, when New, a recent sketch, Undo or Redo
  comes; undo then takes them back as one step.
- **The width**: fine, medium or bold for the pen, the highlighter and shapes;
  small, medium or large for words. The control after the inks shows the one
  in hand as a dot of its size (its tip names it); a press takes the next, and
  [ and ] step down and up. Every launch starts at medium, as it starts with
  black: neither is remembered. In the sketch's units:

  | | fine | medium | bold |
  |---|---|---|---|
  | Pen | 1.8 | 3 | 5.5 |
  | Highlighter | 9 | 16 | 26 |
  | Shapes | 1.5 | 2.5 | 4.5 |
  | Words (size) | 14 | 20 | 30 |
- **The paper**: two fingers, the touchpad's two-finger scroll, Space and
  drag, or the middle button move it; a pinch or Ctrl and the wheel (Ctrl+=
  and Ctrl+−) bring it closer, from 20% to 500%. Ctrl+0 shows the whole
  sketch, at 100% when it fits. A stroke a first finger began is let go when
  a second finger lands.

### Choosing and moving

With **Choose and move** (V) in hand:

- A press on a part chooses it (its line, or anywhere inside words, a
  picture, a box or an ellipse; ink before the picture under it). A drag on
  empty paper draws a box: the parts wholly inside it are chosen. With Shift
  held, a press adds a part or takes it away, and a box adds to what is
  chosen. A press on empty paper chooses nothing.
- The chosen parts show a quiet box round them, a hairline in the accent
  (deepened to read on white), with a round handle at each corner.
- A drag on a chosen part, or inside their box, moves them; a drag on a
  corner grows or shrinks them from the opposite corner, keeping their shape:
  words take a larger size, strokes and shapes their points, a picture its
  box; a line keeps its width.
- Delete or Backspace takes them away; Super+D makes a copy a little down and
  across, chosen; Super+A chooses every part (and picks up Choose); an ink
  (pressed or 1 to 4) colours them, a highlighter taking the theme's yellow
  for black, a picture keeping its own; a width ([, ], or the control) gives
  them that width or size; the arrow keys move them a unit, ten with Shift;
  Esc chooses nothing.
- Super+C puts the chosen parts on the clipboard as Sketch's own (with
  nothing chosen it is Copy as image, as before); Super+V pastes them, a
  little down and across each time the same parts are pasted again, or in
  the middle of the paper in sight when they would land out of it. They paste
  into another sketch too, bringing their pictures.

Each of these is one step to undo, a whole drag included; choosing alone is
none. Undo, redo, another tool, New or another sketch choose nothing. A drag
is kept as how far it moved or grew the parts and applied to the sketch as
it is when it ends: a new ink or width given meanwhile stays, and the drag
lets go when other parts are chosen under it (Delete, undo, a paste landing).
The eraser likewise takes the parts it touched, wherever they are by then.
Shift is read from the press itself; Shift and Space count as let go when
the window loses the front.

### Pictures on the paper

Super+V with a picture on the clipboard (PNG, JPEG, WebP, GIF, BMP or TIFF,
read with `wl-paste`; or picture files copied in Files), or picture files let
go on the window, puts each on the paper: as large as it is, or smaller to
fit well inside the paper in sight, in its middle or where it was let go,
chosen and with Choose in hand. A picture is drawn under all the ink,
highlighters included; Choose moves and scales it; the eraser takes it away
whole. It is copied in beside the sketch (see
[Where sketches live](#where-sketches-live)), so the sketch keeps it whatever
happens to the file it came from.

### The paper

Plain, Dots (a sketch's paper until one is chosen), Squares, or Ruled, a line
of writing apart, chosen from the Paper menu, the one in use marked in the
accent. It is kept with the sketch and comes back when it opens; a new sketch
takes the last one chosen. Changing it changes no ink, so it is not a step to
undo. The guides are only on screen: the picture beside a sketch, a saved PNG
or PDF, a copy, a signature or a drawing put into a PDF are the ink and
pictures on white (or on nothing), never the guides, as the menu says.

Nothing moves for a key or a tool change: they are pressed many times a
minute, so tools, inks, widths, nudges and zoom change at once. Use it,
Recent and Paper grow from their buttons in about 170 ms and fade quicker;
with reduce motion they only fade.

### How it is drawn

Three canvases: the paper's guides; the ink, drawn again when the sketch
changes or every 70 ms while the paper moves (and slid and scaled in
between), pictures first, then highlighters, then the rest; and the wet ink,
the stroke being drawn, alone. While chosen parts are dragged, the ink is
drawn as they would be, and the sketch changes once, when they are let go.
The chosen box and the box being drawn are plain items over the canvases.
`shell/apps/Sketch/Ink.js` holds the parts, how each is drawn, the
straightening, what the eraser touches, and what choosing, moving and
scaling do to a part; `lib/sketch.sh` draws the same parts with
[Pillow](https://pillow.readthedocs.io/) for the picture, so a change to how
a part looks is made in both.

## Where sketches live

```
~/Pictures/Sketches/<date time>.json   the parts, so it opens again editable
~/Pictures/Sketches/<date time>.png    its picture, on white, cut to the ink, twice its size
~/Pictures/Sketches/<date time> pictures/<n>.png|jpg   the pictures pasted into it
$XDG_RUNTIME_DIR/takumi-sketch/stamp.png   the ink alone, handed to takumi pdf stamp
~/.local/share/takumi/signature.png    your signature, when you make a sketch it (docs/documents.md)
```

A sketch is named when its first line is drawn (or a picture is pasted into
it), written a second after the last change, and its picture drawn beside it
then. An emptied sketch, by the eraser or by undo, is written empty, keeps
no picture and leaves the recent strip; one emptied before it was ever
written leaves no file. Each picture is drawn for the sketch it was written
for, one at a time, even when another sketch opens meanwhile.
If writing fails, the current sheet stays open with its unsaved changes.
Closing, switching sheets or exporting retries the write first.
Sketch includes milliseconds in new filenames so drawing on two new sheets
within one second keeps both. Switching sheets cancels a pending paste and
resets the offset for repeated pastes. Closing the window keeps it first.

A pasted picture is copied into the `pictures` folder beside the sketch,
numbered: a PNG or JPEG as it is, anything else as PNG; turned upright when
its camera says so, and no larger than 3000 pixels a side. A part names it
from the sketch's own folder, so a sketch moved together with its pictures
folder stays whole. Undoing a picture leaves its file there.

The `.json`:

```json
{ "takumi": "sketch", "version": 2, "paper": "plain" | "dots" | "squares" | "lines", "items": [
  { "kind": "pen", "color": "#14161b", "width": 3, "points": [[x, y, pressure], …] },
  { "kind": "highlighter", "color": "#ffd166", "width": 16, "points": [[x, y], …] },
  { "kind": "line" | "arrow" | "rect" | "ellipse", "color": "…", "width": 2.5, "from": [x, y], "to": [x, y] },
  { "kind": "text", "color": "…", "size": 20, "at": [x, y], "text": "Plan A" },
  { "kind": "image", "src": "<date time> pictures/1.png", "at": [x, y], "size": [w, h] } ] }
```

in the sketch's own units, a pixel at 100%; a pen without pressure leaves the
third number out; `at` is the top left of words and of a picture. The ink
keeps the colour it was drawn in: a new theme does not recolour old
sketches. Version 1, before paper and pictures, has no `paper` and opens
with dots; it is written as version 2 once it changes. A picture whose file
is gone is left out of the drawing, on screen and in the picture.

Sketch's own parts on the clipboard are `application/x-takumi-sketch`:
`{ "takumi": "sketch-parts", "items": [...] }`, a picture named by its full
path.

## Using it

- **Copy as image**: its picture on white paper, so it reads in a dark chat
  too (`wl-copy --type image/png`). When the clipboard refuses it, Sketch
  says so in its own words; what wl-copy prints is not shown.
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
takumi sketch copy <sketch.json> | --parts                (--parts: the parts on standard input)
takumi sketch paste <sketch.json> [picture…]            the clipboard, or picture files, into it
takumi sketch save <sketch.json> png|pdf [out]
takumi sketch send <sketch.json> phone|nearby
takumi sketch stamp <sketch.json>                      into a PDF, through the Core
takumi sketch signature <sketch.json> [--replace]
takumi pdf stamp [picture.png] [file.pdf] [--page …] [--corner …]
```

All of `takumi sketch` is hidden from the Palette and Intent: the window is
the way in. Exit status: 0 done · 1 it could not be done · 2 usage, no such
sketch, or a place outside your home folder · 3 nothing drawn, nothing
chosen, nothing to paste, no picture, or python-pillow missing · 4
(signature) you have one already.

`takumi sketch paste` prints a line for each thing it made part of the sketch,
for the window: `picture TAB <name> TAB <width> TAB <height>` for a picture
copied in, `parts TAB <JSON>` for Sketch's own parts, any picture in them
from beside another sketch copied in beside this one. The sketch's `.json`
need not be written yet.

## Not yet

- A lasso to choose by; turning parts; a width between the three.
- Pages or layers (Capture Studio's Mark up draws over a screenshot).
- Text over several lines.
- The paper's guides in a saved picture.

## Testing

`test/sketch` runs the commands against a fake clipboard (both ways),
chooser, shell and `takumi phone send` / `takumi share`; where Python has
Pillow it also draws real pictures and PDFs and looks at their pixels (the
size cut to the ink, white paper or none, the highlighter under the pen, a
picture under the ink, no guides), and pastes real pictures (copied in,
numbered, kept as PNG, made smaller, brought along with parts from another
sketch). `test/sketch.js` runs `Ink.js` under node: shapes straightened,
scribbles left alone, the eraser's reach, pressure, a shaking hand, the order
things are drawn in, pictures, choosing, moving, scaling, recolouring and
widths, parts found by themselves when the sketch changed under them (words
written again, a drag, the eraser), and a picture's URL in a folder named
with # or ?.
`test/pdf` covers `--stamp` and `takumi pdf stamp`.

Check on a running Takumi: choosing with a box, moving, growing by each
corner, Shift, Super+D, the arrows, Delete, undo after each; copy and paste
of parts and of a picture from a browser; a picture let go from Files; the
four papers while the paper moves and zooms; the width control and its dot;
the window's look in a light and a dark theme;
pressure with a pen tablet, the eraser end, and hover; a touchscreen's one
finger drawing and two fingers moving and zooming; a touchpad pinch (it
needs niri to pass pointer gestures on).
