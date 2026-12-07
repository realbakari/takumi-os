pragma Singleton
// Computer Health's own sizes, on the shell's scale (Style.space) and its steps, kept here so the shell's own sizes
// file stays the shell's alone. Everything else comes from Style and Theme. See docs/health.md.
import QtQuick
import Quickshell
import "../Look"

Singleton {
    readonly property int windowWidth:  Style.space(1000)
    readonly property int windowHeight: Style.space(700)
    readonly property int pad:          Style.stepRegionWide   // the window's margin
    readonly property int header:       Style.space(36)        // the name and the report button
    readonly property int list:         Style.space(300)       // the areas, one row each
    readonly property int row:          Style.space(48)        // an area in the list
    readonly property int rail:         3                       // the selected area's rail, in the accent
    readonly property int dot:          Style.space(8)         // an area that waits on you, or failed
    readonly property int verb:         Style.space(36)
    readonly property int line:         Style.space(36)        // a row inside an area: a sensor, an app, a check
    readonly property int figureMin:    Style.space(120)       // a figure, at its narrowest
    readonly property int chart:        Style.space(132)       // the battery's health over the months
    readonly property int bar:          Style.space(8)         // the disk, used against free
    readonly property int readable:     Style.space(420)       // a sentence on its own never runs wider than this
    readonly property int sheet:        Style.space(460)       // the report's sheet
    readonly property int check:        Style.space(18)
    readonly property real scrim:       0.55                   // behind the report's sheet
    readonly property int refresh:      60000                  // every area again, while the window is open (ms)
    readonly property int live:         4000                   // memory, the processor and temperatures, while shown
}
