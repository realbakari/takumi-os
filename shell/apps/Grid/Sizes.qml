pragma Singleton
// Grid's own sizes, on the shell's scale (Style.space) and its steps, kept here so the shell's own sizes file stays
// the shell's alone. Everything else comes from Style and Theme. See docs/grid.md.
import QtQuick
import Quickshell
import "../Look"

Singleton {
    readonly property int windowWidth:  Style.space(1080)
    readonly property int windowHeight: Style.space(680)
    readonly property int wideAbove:    Style.space(760)     // from this width the list and the table sit side by side
    readonly property int listWidth:    Style.space(228)
    readonly property int pad:          Style.stepRegion     // the window's margin
    readonly property int inset:        Style.space(14)      // words from the edge of a row
    readonly property int listRow:      Style.space(52)
    readonly property int heading:      Style.space(26)      // a heading in the list: Today, Earlier
    readonly property int act:          Style.space(34)      // a word you press
    readonly property int rail:         Style.space(3)

    // The sheet
    readonly property int text:         Style.space(13)      // a cell's letters
    readonly property int row:          Style.space(28)
    readonly property int column:       112                  // a column nobody has made wider or narrower: the file's units
    readonly property int least:        24
    readonly property int most:         1200
    readonly property int cellPad:      Style.space(8)
    readonly property int heads:        Style.space(28)      // the band the columns are named in
    readonly property int numbers:      Style.space(44)      // the one the rows are counted in
    readonly property int line:         Style.space(40)      // what the cell holds, over the sheet
    readonly property int place:        Style.space(64)      // where you are, before it
    readonly property int reading:      Style.space(34)      // what the choice comes to, under the sheet
    readonly property int grip:         Style.space(5)       // each side of a column's edge that widens it
    readonly property int handle:       Style.space(7)       // the corner that carries a choice on
    readonly property int cellCorner:   Style.space(3)
    readonly property real ruleRow:     0.09                 // the lines under rows, of the foreground
    readonly property real ruleColumn:  0.05                 // and between columns, fainter: a long word crosses them
    readonly property real ruleHeads:   0.22                 // under the headings
    readonly property real wash:        0.16                 // a cell's own colour behind it
    readonly property real pressed:     0.45                 // the rim of what a formula reads, of the accent
    readonly property int spare:        40                   // empty rows kept under what is in use
    readonly property int spareColumns: 6
    readonly property int swatch:       Style.space(26)
    readonly property int lookWidth:    Style.space(316)

    readonly property int poll:         60000                // the list is read again this often: files change outside too (ms)
    readonly property int glance:       4000                 // and the open table's file, while the window has the keys (ms)
    readonly property int hush:         5000                 // what an action said stays in the bar this long (ms)
    readonly property int shown:        8000                 // what another changed stays marked this long (ms)
    readonly property int findPause:    140                  // typing stops this long, and the words are looked for (ms)
}
