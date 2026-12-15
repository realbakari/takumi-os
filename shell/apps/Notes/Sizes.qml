pragma Singleton
// Notes' own sizes, on the shell's scale (Style.space) and its steps, kept here so the shell's own sizes file
// stays the shell's alone. Everything else comes from Style and Theme. See docs/notes.md.
import QtQuick
import Quickshell
import "../Look"

Singleton {
    readonly property int windowWidth:  Style.space(940)
    readonly property int windowHeight: Style.space(660)
    readonly property int wideAbove:    Style.space(720)     // from this width the list and the note sit side by side
    readonly property int listWidth:    Style.space(280)
    readonly property int measure:      Style.space(560)     // the widest a line of writing gets: about 62 letters of the writing size
    readonly property int writing:      Style.space(16)      // a note's own letters: larger than the shell's body, for reading at length
    readonly property int heading:      Style.space(26)      // a heading in the list: Pinned, Today, Earlier
    readonly property real leading:     1.3                  // the lines of a note drawn for reading
    readonly property real bodyInk:     0.80                 // a note's words under its title, of the foreground
    readonly property int pad:          Style.stepRegionWide // the window's margin
    readonly property int inset:        Style.space(14)      // words from the edge of a row
    readonly property int field:        Style.space(40)
    readonly property int row:          Style.space(56)
    readonly property int act:          Style.space(34)      // a word you press
    readonly property int rail:         Style.space(3)
    readonly property real rule:        0.08                 // a hairline between regions, of the foreground
    readonly property int pause:        1000                 // typing stops this long, and the note is kept (ms)
    readonly property int findPause:    180                  // and this long in the field, and the notes are looked through (ms)
    readonly property int poll:         60000                // the list is read again this often: files change outside too (ms)
    readonly property int hush:         5000                 // what an action said stays in the bar this long (ms)
}
