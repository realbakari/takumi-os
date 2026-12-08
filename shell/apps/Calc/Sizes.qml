pragma Singleton
// Calculator's own sizes, on the shell's scale (Style.space) and steps.
import QtQuick
import Quickshell
import "../Look"

Singleton {
    readonly property int windowWidth:   Style.space(480)
    readonly property int windowHeight:  Style.space(680)
    readonly property int columnMax:     Style.space(420)   // narrow/half-screen column
    readonly property int wideAbove:     Style.space(860)   // switches to two-column studio split
    readonly property int wideMax:       Style.space(1040)  // the two-column measure
    readonly property int wideMost:      Style.space(1400)  // on a screen-wide window, never wider
    readonly property real wideShare:    0.72               // of the window, between the two
    readonly property int deckWideWidth: Style.space(356)   // keypad stays proportionate in full-screen
    readonly property int pad:           Style.stepRegionWide
    readonly property int headerHeight:  Style.space(40)
    readonly property int chipHeight:    Style.space(28)
    readonly property int rowHeight:     Style.space(40)
    readonly property int heroHeight:    Style.space(84)
    readonly property int heroValue:     Style.space(52)
    readonly property int heroValueWide: Style.space(68)
    readonly property int lensHeight:    Style.space(30)
    readonly property int graphHeight:   Style.space(172)
    readonly property int graphWideH:    Style.space(220)
    readonly property int keyHeight:     Style.space(46)
    readonly property int sciKeyHeight:  Style.space(28)
    readonly property int resultMaxW:    Style.space(200)
}
