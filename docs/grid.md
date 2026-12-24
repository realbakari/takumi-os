# Grid

Grid is a table that works itself out: rows and columns you type into, and
formulas that say your own headings. It is a window of its own
(`shell/apps/grid.qml`, opened by `takumi grid open` or the Palette's **Grid**
row). What you make is a plain file in a folder that is yours, and you, a
command and an agent can all work in one table at once.

## What it does

**Tables.** In a wide window the list is at the left (**Today**, **Yesterday**,
**This week**…, newest first) and the open table at the right; in a narrow one
there is one of them at a time. **New table** starts one, **Start from a
budget** makes a small one with sums in it already. The bar says the table's
name and the number of rows. While you type, it identifies the cell being
edited. **Keeping…** means a write is pending. **Kept** means it finished.
Ctrl+S commits the current cell immediately. If a write fails, Grid stays
open with **Try again**, **Make a copy** and **Discard…**. Only confirming
**Discard and close** abandons a failed write.

Ctrl+O searches table names and the text or formula entered in every cell.
Switching tables keeps undo and redo for up to 16 other tables for this
session. An outside change to a closed file invalidates its history. Hold or
right-click a table in the list to copy it, name it, show its file in Files or
move it to the Trash, where **Put it back** (or Ctrl+Z) brings it back.

**Typing.** Type on a cell to write over it, Enter to go on inside it. Enter
again goes down, Tab goes right, and Enter after a run of Tabs goes back under
where the run began. What is typed is taken for what it looks like: `$1,200`
is money, `15%` a percent, `3 Dec` a day; `007`, `099 123 456`, `1E5`, `1.2.10`
and a long card number stay as they are typed. A word in front, `'`, keeps anything as words. Numbers and days
are written as they are where you live (a comma for the point in German).

**A formula says your headings.** The first row names the columns. In any
row, `=Price * Count` is this row's price times this row's count;
`=SUM(Price)` is the whole column, without the heading, the cell itself or
the totals in it. Rename the heading and every formula follows. `A1`,
`$A$1` and `B2:B9` work too, and a heading with spaces goes in brackets:
`=[Unit price] * 2`. While a formula is typed:

- the functions and headings that fit are offered, Tab takes one;
- what a function wants is said over the line, the part you are at in bold;
- pressing a cell writes it into the formula: its heading when it is in the
  same row, its name when it is not; F4 goes round the `$` ways;
- what the formula reads is outlined in the sheet.

**No answer says why.** A cell that cannot be worked out shows a word or two
in red (**not a number**, **reads itself**), and the line under the sheet says
the reason when you are on it. Red means only that.

**The figures under the sheet** are the sum, average, least and most of what
is chosen. Press one and it is written under the numbers as a formula. Alt+=
puts the sum there at once.

**Looks.** **Look** opens one card: money, percent, day and time, decimals,
bold, italic, side, and six colours in the theme's own tones for the letters
and for what is behind them. Columns can be pulled wider, or fitted by a double
press on their edge.

**Moving things.** The small square at the corner of a choice carries it on:
1, 2 goes on as 3, 4; Monday as Tuesday; a formula with its references
following. Cut and paste moves cells and every formula that read them follows.
An immediate paste waits for the new clipboard contents. If copying fails,
the source cells stay in place and Grid leaves the destination alone.
Rows and columns can be added, taken out, sorted by.

**Working with an agent.** When someone else changes the open table (an agent
through the commands, an editor, a sync folder), the cells they changed are
marked in violet and the line under the sheet says who changed how many. Their
change is one step of the window's Undo. What you are typing at that moment
follows the cell through a single verified row or column insertion or
deletion. If the edited cell disappeared, was overwritten or cannot be
located reliably after a sort or a batch of edits, the draft stays visible.
Check the proposed address before choosing **Replace** or **Cancel edit**.
When the open
file is renamed the window goes with it; when it is deleted, or something else
is written in its place, nothing is written over that: the line says so, and
**Make a copy** keeps what the window holds.

## Keys

| Keys | What they do |
|---|---|
| arrows, Page Up, Page Down, Home, End | go; with Shift, choose; with Ctrl, to the end of what is filled |
| Enter, F2 | into the cell; Enter again keeps it and goes down, Shift+Enter up, Tab right |
| Escape | leaves the cell as it was; closes a menu; clears the outline of what was copied |
| Ctrl+S | commit the current edit and retry a pending write |
| Ctrl+Z, Ctrl+Shift+Z | undo, redo |
| Ctrl+C, Ctrl+X, Ctrl+V | copy, cut, paste, to and from other programs too |
| Escape after a cut | cancel the move. Pasting a copy leaves the source cells intact |
| Ctrl+D, Ctrl+R | carry the first row down, the first column right |
| Alt+= | the sum of the numbers above, or of what is chosen, under it |
| F4 | in a formula, hold the row, the column, both or neither |
| Ctrl+B, Ctrl+I | bold, italic |
| Ctrl+A, Ctrl+Space, Shift+Space | everything, the column, the row |
| Ctrl+F, Ctrl+O, Ctrl+N | find in the table, find a table, a new one |
| Shift+F10, Menu | the menu of what is chosen |

## The file

`~/Documents/Tables/<name>.grid`, or the folder you name in
`~/.config/takumi/grid.toml` (`folder = "~/Sync/Tables"`): any folder a sync
program keeps works. A table is JSON with one cell a line, each as it was
typed, so git and a diff can read it:

```
{"takumi": "table", "version": 1, "heading": true, "widths": {}, "cells": {
"A1": "What",
"B1": "Price",
"B4": "=SUM(Price)"
}}
```

It is a kind of file of its own (`application/vnd.takumi.grid+json`,
`default/mime/takumi.xml`), so Files opens it in Grid. Whoever writes takes a
lock, reads the file again if it changed, puts its change on top and puts a
whole new file in its place (`lib/grid/engine.py`): two changes at once both
stay, and a power cut leaves the old file or the new one. The window keeps the
lock from a change until it is written, so a command waits that moment; when
another program, which knows no lock, moves rows under a change not yet
written, neither is guessed at: the window keeps its own to be copied. A file
that is no table, one from a newer Takumi, or one with cells Grid does not know
is never written over.

**In and out.** Grid is the [default table app](apps.md#default-apps).
Opening a CSV or TSV creates a new table, just like **Make a table from
a file**. Grid detects the separator in CSV and uses tabs in TSV unless
the file declares a separator. It keeps codes as words and leaves the
original untouched. **Copy its
values to a CSV file** and **Copy it to a spreadsheet file** (`.ods`, with
formulas and looks, for LibreOffice, Excel and the rest) write a new file next
to your table and never over one that is there. A formula
that says something cells cannot (a heading with a subtotal between its rows)
goes out as its answer. In a CSV, words that begin like
a formula (`=…`, `@…`) get a `'` in front, so no other program runs them;
Grid takes it off again when it reads one.

## The commands

```
takumi grid new Trip "What | Price | Count | Cost" "Train | 40 | 2 | =Price * Count"
takumi grid show Trip            its cells, with the formula beside each answer
takumi grid set Trip B3 "95 | 3"
takumi grid sort Trip Price down
takumi grid style Trip Price form=money:€ bold
takumi grid export Trip ~/Desktop/trip.ods
```

`list`, `show`, `new`, `import` and `export` change nothing that is there and
run at once; `export` into a hidden folder asks first. `set`, `clear`,
`insert`, `delete`, `sort`, `style`, `headings` and `rename` are risk 1: an
agent asks before the first. Each says its way back as it runs
(`takumi grid back <change>`), so one [Undo for the day](undo.md) lists it. The
last sixty changes are kept for fourteen days, in
`~/.local/state/takumi/grid/`, and follow a table to its new name. A cell
changed again since is not put back, and rows added, taken out or sorted go back
only while the whole table is as that left it: the command says so and leaves
the table alone.

## How it is built

- `lib/grid/formula.py` reads a formula and works it out: 104 functions, each
  with the words it wants, and every error a sentence. It runs nothing and
  opens nothing.
- `lib/grid/table.py` is a table: what a typed line is, how an answer is
  shown, and what inserting, sorting, moving and filling do to every formula.
- `lib/grid/engine.py` holds the files, the lock, the ways back, and the
  window's side: `takumi grid serve` answers a line of JSON for each request,
  and sends only the cells that changed.
- `lib/grid/ods.py` writes a spreadsheet file.
- `shell/apps/Grid/` is the window. `Moves.js` is where the keys go and what
  an area is called; `Cells.qml` draws only the cells in sight, so a long table
  costs no more than a short one.

Python only, from what every Takumi has; nothing here goes to the network.
[test/grid](testing.md) runs all of it.

## What it does not do

No `.xlsx` or `.ods` in: save it as CSV first, or open it in LibreOffice. No
charts but the small line a cell can draw (`=SPARK(Price)`), no sheets in a
sheet, no joined cells, no two people in one table over the network (a shared
folder works, a change at a time). A table holds 20,000 rows and 702 columns,
200,000 cells filled.
