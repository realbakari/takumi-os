pragma Singleton
// Vault's own sizes, on the shell's scale (Style.space) and steps.
import QtQuick
import Quickshell
import "../Look"

Singleton {
    readonly property int windowWidth:  Style.space(560)
    readonly property int windowHeight: Style.space(720)
    readonly property int pad:          Style.stepRegionWide
    readonly property int rowHeight:    Style.space(56)
    readonly property int lineHeight:   Style.space(40)   // one line of an open login: what it is, its value, what to do (a button, with room round it)
    readonly property int form:         Style.space(640)   // a form, at its widest
    readonly property int formPair:     Style.space(520)   // and from here two fields share a line
    readonly property int labelWidth:   Style.space(92)
    readonly property int tile:         Style.space(36)   // the letter a login or a code is known by
    readonly property int ringSize:     Style.space(18)
    readonly property int buttonHeight: Style.space(34)
}
