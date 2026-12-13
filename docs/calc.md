# Calculator

Open Calculator from the Palette. Enter keeps a line and starts the next.
The sheet evaluates from the top, so changing a variable also updates its
later uses and any visible graph. Type `price = 2.00`, then `price * 3`.
The wheel changes the first decimal literal in a row by one unit of its
last written place. Crossing 2.00 keeps the hundredths. Base literals and
numbers grouped with underscores stay as written.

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
you edit the new sheet. This recovery lasts only in the open window.
In a short window the keypad contracts and scrolls when needed.

The page and engine live in `shell/apps/Calc/`. Run `node test/calc.js`
to check the parser, graph samples, number changes, clear recovery and
clipboard replies.
