// The Guide's own measures; everything else is in Look.
pragma Singleton
import QtQuick
import "../Look"

QtObject {
    readonly property int windowWidth:  Style.space(980)
    readonly property int windowHeight: Style.space(700)
    readonly property int contents:     Style.space(236)   // every page's name, at the left
    readonly property int outline:      Style.space(200)   // this page's headings, at the right
    readonly property int wideAbove:    Style.space(760)   // the names beside the page; narrower, one at a time
    readonly property int outlineAbove: Style.space(1120)
    readonly property int measure:      Style.space(620)   // a line of reading: about 75 letters
    readonly property int front:        Style.space(920)
    readonly property int column:       Style.space(270)   // a group on the front
    readonly property int stackBelow:   Style.space(420)   // a table's row becomes a few lines
    readonly property int reading:      Style.space(15)    // the page's words
    readonly property real leading:     1.5
    readonly property int number:       Style.space(26)    // a step's number, in its ring
    readonly property int row:          Style.space(34)
    readonly property int icon:         Style.space(16)
}
