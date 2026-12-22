pragma Singleton
// Computer Health's own sizes, on the shell's scale (Style.space) and its steps, kept here so the shell's own sizes
// file stays the shell's alone. Everything else comes from Style and Theme. See docs/health.md.
import QtQuick
import Quickshell
import "../Look"

Singleton {
    readonly property int windowWidth:  Style.space(1180)
    readonly property int windowHeight: Style.space(700)
    readonly property int pad:          Style.stepRegionWide   // the window's margin
    readonly property int list:         Style.space(520)       // the computer drawn part by part, a row each
    readonly property int row:          Style.space(56)        // a part: its drawing, its name, its state
    readonly property int rowMin:       Style.space(44)        // a part's row when a short window must hold them all
    readonly property int rowMax:       Style.space(84)        // a part's row in a tall window
    readonly property int rail:         3                       // the selected area's rail, in the accent
    readonly property int dot:          Style.space(8)         // an area that waits on you, or failed
    readonly property int verb:         Style.space(36)
    readonly property int line:         Style.space(36)        // a row inside an area: a sensor, an app, a check
    readonly property int figureMin:    Style.space(120)       // a figure, at its narrowest
    readonly property int chart:        Style.space(132)       // the battery's health over the months
    readonly property int bar:          Style.space(8)         // the disk, used against free
    readonly property int readable:     Style.space(420)       // a sentence on its own never runs wider than this
    readonly property int sheet:        Style.space(460)       // the report's sheet
    // The drawing (Vessel.qml), and the case round the parts inside the computer.
    readonly property int inset:        Style.stepItem + Style.stepSnug   // from the row's edge to the drawing: the case stands on the page's own
    readonly property int vessel:       Style.space(176)       // a part's drawing, at its narrowest
    readonly property int vesselNarrow: Style.space(96)        // the narrowest that still reads as the parts; below it, names alone
    readonly property int tightBelow:   Style.space(980)       // narrower than this, the drawing and the gaps give way to the chosen part
    readonly property int stackBelow:   Style.space(820)       // and narrower than this, the parts and the chosen one take turns
    readonly property int vesselMax:    Style.space(420)       // and at its widest, in a window as wide as the screen
    readonly property real listShare:   0.46                   // of the window, for the drawing and its names
    readonly property int words:        Style.space(344)       // beside the drawing: the line, the name, the state
    readonly property int wordsTight:   Style.space(328)       // the same with the short line
    readonly property int detailMin:    Style.space(380)       // the chosen part's own words and figures, at their narrowest beside the list
    readonly property int detailMax:    Style.space(760)       // the chosen part's own words and figures never run wider
    readonly property int vesselPad:    Style.space(10)
    readonly property int vesselGap:    Style.space(6)
    readonly property int caseRadius:   Style.space(10)
    readonly property int tie:          Style.space(28)        // the line from a part to its name
    readonly property int tieTight:     Style.space(12)
    readonly property int barTall:      Style.space(14)        // memory, and the disk
    readonly property int blockTall:    Style.space(20)        // a drive, the battery, a fan
    readonly property int blockMin:     Style.space(14)
    readonly property real blockShare:  0.7                    // the drives never fill the row: they are blocks, not a bar
    readonly property int cellWide:     Style.space(72)        // the battery
    readonly property int cellNub:      Style.space(3)
    readonly property int chipMax:      Style.space(52)        // the processor, however tall the row
    readonly property int tubeWide:     Style.space(7)         // a sensor
    readonly property int stud:         Style.space(4)         // a security check, on the lid
    readonly property int dash:         Style.space(3)
    readonly property int arrowHead:    Style.space(4)
    readonly property int coresDrawn:   64                     // more cores than this are not drawn one by one
    readonly property int disksDrawn:   6
    readonly property int sensorsDrawn: 6
    readonly property int fansDrawn:    4
    readonly property int waitingDrawn: 12
    readonly property real caseInk:     0.22                   // the case, and the line to a chosen part
    readonly property real fillInk:     0.30                   // what fills a part, of its line's colour
    readonly property real dashInk:     0.32                   // a part that reports nothing
    readonly property int refresh:      60000                  // every area again, while the window is open (ms)
    readonly property int live:         4000                   // memory, the processor and temperatures, while shown
}
