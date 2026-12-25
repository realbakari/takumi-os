pragma Singleton
// Pulse's own sizes, on the shell's scale (Style.space) and its steps. Everything else comes from Style and
// Theme. See docs/pulse.md.
import QtQuick
import Quickshell
import "../Look"

Singleton {
    readonly property int windowWidth:  Style.space(1180)
    readonly property int windowHeight: Style.space(760)
    readonly property int pad:          Style.stepRegionWide   // the window's margin
    readonly property int stackBelow:   Style.space(800)       // narrower than this, one column
    readonly property real bandShare:   0.34                   // of the window's height: the last two minutes
    readonly property real bandShareStacked: 0.24              // and in one column, where the programs need the height
    readonly property int bandMin:      Style.space(150)
    readonly property int bandMinStacked: Style.space(96)
    readonly property int bandMax:      Style.space(360)
    readonly property int names:        Style.space(190)       // beside the band: who each ribbon is
    readonly property int tie:          Style.space(14)        // from a ribbon to its name
    readonly property int row:          Style.space(40)        // a program
    readonly property int rowsLeast:    5                      // programs listed, however low the window
    readonly property real listShare:   0.56                   // of the page's width: the programs
    readonly property int figure:       Style.space(64)        // a column of figures in a row
    readonly property int bar:          Style.space(6)         // a row's share is a little under it, memory's bar twice it
    readonly property int share:        Style.space(64)        // a row's share: its track, the same in every row
    readonly property int trail:        Style.space(56)        // the chosen program's own two minutes
    readonly property int verb:         Style.space(32)        // a button's height
    readonly property int find:         Style.space(180)       // the field that finds a program by name
    readonly property int findMin:      Style.space(110)       // and at its narrowest, beside long words
    readonly property int dot:          Style.space(6)
    readonly property int kept:         60                     // readings: two minutes at one every two seconds
    readonly property int ribbons:      4                      // programs drawn by name; the rest are one ribbon
    readonly property int hold:         700                    // milliseconds a press is held to end a program
    readonly property int namesSaid:    4                      // names said of what started or quit, then "and 3 more"
    readonly property int patience:     5000                   // milliseconds a program asked to quit is given before it is said
    readonly property var steps:        [1, 2, 5, 10, 25, 50, 100]   // the band's full height, the smallest that holds it
    readonly property var inks:         [0.62, 0.42, 0.28, 0.18]   // a ribbon's strength, the busiest first
    readonly property real restInk:     0.09                   // everything not named
    readonly property real quietBelow:  0.5                    // percent: under this a program is quiet
    readonly property int flows:        1024                   // bytes a second: under this nothing is passing
    readonly property real waits:       5                      // percent of ten seconds: over this, waiting is said
    readonly property int leanEvery:    10000                  // ms between looks at which apps rest
}
