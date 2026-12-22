# Calculator

Open Calculator from the Palette and type: the line has the keys as the
window opens. Enter keeps a line and starts the next; Up and Down go between them.
The sheet evaluates from the top, so changing a variable also updates its
later uses and any visible graph. Type `price = 2.00`, then `price * 3`.
The wheel changes the first decimal literal in a row by one unit of its
last written place. Crossing 2.00 keeps the hundredths. Base literals and
numbers grouped with underscores stay as written.

An answer is shown grouped in thousands (`1,234,567`), and the sheet reads
a number written that way back. Inside a function's brackets a comma parts
its numbers instead: `max(1,234)` is 234. Copying an answer (pressing it,
Ctrl+C on its line, or Copy under it) puts its plain digits on the
clipboard, `1234567`, so it pastes into any line or any other app.

Units are written as they are named, whatever case you typed: `1000 mb in
gb` answers `1 GB`, `212 f in c` and `212°F in °C` answer `100 °C`.

Angles are in radians until you say otherwise. While a line uses sin, cos,
tan or their inverses, the bar says which, Rad or Deg; pressing it turns
the whole sheet and its graph the other way. In degrees `sin(30)` is 0.5
and `asin(0.5)` is 30.

When a line has no answer it says why under its own words, in your
language: "Nothing divides by zero", "No number is called rent". The
engine returns the sentence with its placeholders and what fills them, and
the page says it through `Words.tr`.

Powers associate to the right. `-2^2` gives −4, `(-2)^2` gives 4 and
`2^-2` gives 0.25. Select an answer to see its other forms. For −42 the
hexadecimal and binary forms are `-0x2A` and `-0b101010`. Both can be
entered directly. The clipboard message reports the result of wl-copy.

With no value assigned to x, try `sqrt(-x)`. The sheet probes half-unit
steps from −10 to 10 for a real value, then samples the visible range for
the curve. A very narrow domain can fall between probes. Hover for a
coordinate and use the wheel over the graph to zoom.

Clear or Ctrl+L empties the sheet. Undo clear or Ctrl+Z restores the
previous lines, selected row, result details and graph setting until
you edit the new sheet.

The sheet is kept as you type in `~/.local/state/takumi/calc/sheet.json`
and is there when Calculator opens again, at the line you were on. So are
what Clear took (Undo clear still brings it back after a close, until the
next edit), degrees or radians and whether the keypad shows. A file that is
not a sheet is left alone and an empty page starts.

In a short window the keypad contracts, down to keys as tall as the
scientific row, and scrolls past that: beside the sheet from 860 px wide,
under it below that. No row ever sits under the bar.

The page and engine live in `shell/apps/Calc/`. Run `node test/calc.js`
to check the parser, grouped numbers read back, units, the reasons with
their placeholders, degrees and radians, graph samples, number changes,
clear recovery, the sheet kept and read back, and clipboard replies.
