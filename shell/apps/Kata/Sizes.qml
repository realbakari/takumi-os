pragma Singleton
// Kata's own sizes, on the shell's scale (Style.space). Everything else comes from Style and Theme. See docs/kata.md.
import QtQuick
import Quickshell
import "../Look"

Singleton {
    readonly property int windowWidth:  Style.space(960)
    readonly property int windowHeight: Style.space(720)
    readonly property int split:        Style.space(796)
    readonly property int sidebar:      Style.space(272)
    readonly property int composer:     Style.space(628)
    readonly property int column:       Style.space(500)     // reading width for plans and simple apps
    readonly property int spread:       Style.space(820)
    readonly property int cell:         Style.space(225)
    readonly property int verb:         Style.space(40)
    readonly property int verbSmall:    Style.space(28)
    readonly property int number:       Style.space(26)      // the room a step's number has
    readonly property int track:        Style.space(6)
    readonly property int knob:         Style.space(18)
    readonly property int slide:        Style.space(30)      // tall enough for a fingertip
    readonly property int poll:         3000                 // what is so now is read again this often (ms)
    readonly property int settle:       250                  // an editor that saves in two goes is read once
}
