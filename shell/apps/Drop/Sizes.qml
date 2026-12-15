pragma Singleton
// Drop's own sizes, on the shell's scale (Style.space) and its steps. Everything else comes from Style and
// Theme. See docs/drop.md.
import QtQuick
import Quickshell
import "../Look"

Singleton {
    readonly property int windowWidth:  Style.space(980)
    readonly property int windowHeight: Style.space(640)
    readonly property int pad:          Style.stepRegionWide   // the window's margin
    readonly property int stackBelow:   Style.space(760)       // narrower than this, the code goes on top
    readonly property int codeMin:      Style.space(200)       // the code's side
    readonly property int codeMax:      Style.space(560)
    readonly property real codeShare:   0.46                   // of the page's width
    readonly property int quietZone:    4                      // modules of clear ground round the code, as the standard asks
    readonly property real markShare:   0.22                   // of the code's side: Takumi's mark in its middle (level H loses 0.3)
    readonly property int ringGap:      Style.space(10)        // from the plate to the time left round it
    readonly property int ringWide:     Style.space(3)
    readonly property int row:          Style.space(44)        // a file
    readonly property int taker:        Style.space(26)        // who is taking it, under the file
    readonly property int tie:          Style.space(18)        // from a file to who takes it
    readonly property int bar:          Style.space(3)         // how far a file has gone
    readonly property real shutPlate:   0.14                   // the code's opacity while the firewall keeps phones out
    readonly property int verb:         Style.space(32)        // a button's height
    readonly property int dot:          Style.space(6)
    readonly property int listMax:      Style.space(720)       // the lists keep to a measure
    readonly property int minutes:      10                     // how long a Drop stays open
    readonly property int patience:     20000                  // a page that has not opened by then is stopped (ms)
}
