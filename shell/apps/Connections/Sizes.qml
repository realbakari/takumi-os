pragma Singleton
// Connections' own sizes, on the shell's scale (Style.space) and its steps. Everything else is Style and Theme.
import QtQuick
import Quickshell
import "../Look"

Singleton {
    readonly property int windowWidth:  Style.space(1280)
    readonly property int windowHeight: Style.space(840)
    readonly property int pad:          Style.stepRegionWide
    readonly property int buttonHeight: Style.space(34)
    readonly property real mapShare:    0.56                 // how much of the window's height the map may take
    readonly property int mapLeast:     Style.space(96)      // with less room than this there is no map, and the programs have it
    readonly property int readouts:     Style.space(80)      // the row of counts under the map
    readonly property int readout:      Style.space(128)     // one count's width
    readonly property int find:         Style.space(200)     // the line that finds a program
    readonly property int trendHeight:  Style.space(40)
    readonly property int rowHeight:    Style.space(52)      // a program: its name and where it reaches
    readonly property int lineHeight:   Style.space(24)      // one connection, one door, one line of the log
    readonly property int sideWidth:    Style.space(380)     // what is listening and what changed, beside the programs
    readonly property int sideAbove:    Style.space(820)     // from this width they sit beside; under it, below
    readonly property int every:        3000                 // milliseconds between two readings
    readonly property int kept:         100                  // readings the trend keeps: five minutes of them
    readonly property int logged:       200                  // changes the log keeps
    readonly property int shareBar:     Style.space(4)       // a program's bar: its part of the busiest's count
    readonly property int shareWidth:   Style.space(64)      // and its track, the same for every program
    readonly property int tally:        Style.space(40)      // a program's count, right-aligned in its own column
}
