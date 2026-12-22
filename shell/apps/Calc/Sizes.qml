pragma Singleton
// Calculator's own sizes, on the shell's scale (Style.space) and steps.
import QtQuick
import Quickshell
import "../Look"

Singleton {
    readonly property int windowWidth:   Style.space(480)
    readonly property int windowHeight:  Style.space(680)
    readonly property int wideAbove:     Style.space(860)   // from here the keypad stands at the right
    readonly property int deckWideWidth: Style.space(356)   // keypad stays proportionate in full-screen
    readonly property int pad:           Style.stepRegionWide
    readonly property int chipHeight:    Style.space(28)   // a word in the window's bar
    readonly property int rowHeight:     Style.space(40)
    readonly property int heroHeight:    Style.space(64)
    readonly property int heroValue:     Style.space(40)   // the answer: the one large size
    readonly property int heroValueWide: Style.space(48)
    readonly property int lensHeight:    Style.space(30)
    readonly property int graphHeight:   Style.space(172)
    readonly property int graphWideH:    Style.space(220)
    readonly property int keyHeight:     Style.space(46)
    readonly property int keyLeast:      Style.space(25)   // and in a low window, so the last row stays in sight
    readonly property int sciKeyHeight:  Style.space(28)
    readonly property int resultMaxW:    Style.space(200)
}
