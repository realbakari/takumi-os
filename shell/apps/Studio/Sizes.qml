pragma Singleton
// Capture Studio's own sizes, on the shell's scale (Style.space) and its steps, kept here so the shell's
// own sizes file stays the shell's alone. Everything else comes from Style and Theme. See docs/capture.md.
import QtQuick
import Quickshell
import "../../Look"

Singleton {
    readonly property int windowWidth:  Style.space(1120)
    readonly property int windowHeight: Style.space(740)
    readonly property int windowMinWidth:  Style.space(760)
    readonly property int windowMinHeight: Style.space(520)
    readonly property int pad:          Style.stepRegion      // the window's margin
    readonly property int header:       Style.space(40)       // the name and the count
    readonly property int takeHeight:   Style.space(36)       // the buttons that start a capture
    readonly property int pane:         Style.space(340)      // the selected capture, and its verbs
    readonly property int tileMin:      Style.space(168)      // a capture in the library, at its narrowest
    readonly property int tileRatio10:  625                   // its height, in thousandths of its width (16:10)
    readonly property int tileRadius:   Style.space(10)
    readonly property int dayHeight:    Style.space(34)       // a day's name over its captures
    readonly property int verbHeight:   Style.space(36)
    readonly property int preview:      Style.space(188)      // the selected capture's picture in the pane
    readonly property int previewRadius: Style.space(12)
    readonly property int chip:         Style.space(22)       // a video's length over its picture
    readonly property int ring:         2                     // the selected capture's outline
    readonly property int boxLine:      2                     // a part to hide, outlined
    readonly property int regionRow:    Style.space(40)       // a part found, in the blur pane's list
    readonly property int check:        Style.space(18)
    readonly property real scrimChip:   0.55                  // under a video's length, so it reads on any picture
    readonly property real offLine:     0.45                  // a part found and left showing
    readonly property int poll:         3000                  // the library is read again this often (ms)
    readonly property int pollAway:     1000                  // while a capture is being taken
    readonly property int awayFor:      25000                 // the window comes back after this, whatever happened
    readonly property int saidFor:      6000                  // what a verb said stays this long
}
