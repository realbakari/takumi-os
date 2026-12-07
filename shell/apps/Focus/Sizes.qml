pragma Singleton
// Focus's own sizes, on the shell's scale (Style.space) and its steps, kept here so the shell's own sizes file
// stays the shell's alone. Everything else comes from Style and Theme. See docs/focus.md.
import QtQuick
import Quickshell
import "../Look"

Singleton {
    readonly property int windowWidth:  Style.space(600)
    readonly property int windowHeight: Style.space(760)
    readonly property int column:       Style.space(420)     // the line length every page keeps to
    readonly property int pad:          Style.stepRegionWide // the window's margin
    readonly property int field:        Style.space(48)
    readonly property int chip:         Style.space(34)
    readonly property int verb:         Style.space(40)
    readonly property int verbSmall:    Style.space(28)
    readonly property int kindRow:      Style.space(54)
    readonly property int appRow:       Style.space(36)
    readonly property int rail:         Style.space(3)
    // The one large number: the time left. Tabular, light, and the only thing that changes while you work.
    readonly property int clock:        Style.space(88)
    readonly property int clockSmall:   Style.display        // in a narrow or short window
    readonly property int clockUnit:    Style.heading
    readonly property int compactBelow: Style.space(360)     // shorter than this, the session is one calm line
    // The week: seven bars, today's in the accent.
    readonly property int barArea:      Style.space(76)
    readonly property int barWidth:     Style.space(22)
    readonly property int barRadius:    Style.space(4)
    readonly property int barStub:      2
    readonly property real barRest:     0.20                 // a day that is not today, of the foreground
    readonly property real barNone:     0.08                 // a day with nothing yet
    readonly property int poll:         3000                 // the session is read again this often (ms)
    readonly property int maxMinutes:   480
}
