// The Updates window's own measures: every size, strength and time it uses, named once. The rest are the shell's
// own Style tokens. See docs/updates.md, "The Updates window".
pragma Singleton
import QtQuick
import "../Look"

QtObject {
    readonly property int windowWidth:   Style.space(880)
    readonly property int windowHeight:  Style.space(680)
    readonly property int column:        Style.space(680)   // the page's measure: the change list and the steps
    readonly property int act:           Style.space(32)    // a word you press
    readonly property int row:           Style.space(30)    // a package's line
    readonly property int nameWidth:     Style.space(250)   // a package's name, before its versions
    readonly property int versionWidth:  Style.space(150)   // one version, from or to
    readonly property int dot:           Style.space(10)    // a step's mark on the rail
    readonly property int rail:          Style.space(78)    // the steps' band: marks, two lines of names, a clock
    readonly property int tick:          Style.space(4)     // a package on the field: one tick each, at its narrowest
    readonly property int tickWide:      Style.space(22)    // and at its widest, when there are few
    readonly property int tickTall:      Style.space(22)
    readonly property int tickGap:       Style.space(2)
    readonly property int logTall:       Style.space(150)   // pacman's last lines
    readonly property int shownChanges:  12                 // Takumi's own changes listed before "and N more"
    // Strengths, as alpha over the ink.
    readonly property real waitingTick:  0.12               // a package not yet fetched
    readonly property real fetchedTick:  0.38               // downloaded, not yet installed
    readonly property real ledger:       0.18               // the line beside Takumi's own changes
    // Times.
    readonly property int poll:          700                // how often a running update is read again (ms)
}
