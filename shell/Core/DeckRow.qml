// A row in a deck (Connections, Sound), in the Palette's row language: rows of one kind share one surface
// (DeckGroup.qml), a hairline between them inset to where the words start, and the current one (the network you
// are on, the output in use) is the accent's rail with the accent's wash, as the Palette's chosen row, not a
// lit box. The line beside a lit row (current, under the pointer, pressed) steps aside, as the Palette's do.
import QtQuick
import "../Look"
import "../Parts"

Pressable {
    id: row
    property bool current: false
    property Item above: null              // the row over this one in its group; none for the first
    property real lineStart: Style.space(12) + Style.iconSmall + Style.space(10)   // where the words start
    readonly property bool lit: current || hovered || pressed
    width: parent ? parent.width : 0
    radius: Style.concentric(Style.tileRadius, Style.stepTight)
    selected: false
    color: pressed ? Theme.tint(Style.fillPressed) : current ? Theme.accentTint(Style.fillSelected) : hovered ? Theme.tint(Style.fillHover) : "transparent"
    Accessible.selected: current

    RowRail { visible: row.current }
    Rectangle {
        visible: row.above !== null && !row.lit && !row.above.lit
        x: row.lineStart; width: row.width - x - Style.space(12)
        y: 0   // on the seam with the row above: rows in a group sit edge to edge
        height: Style.hairline
        color: Theme.tint(Style.lineHair)
    }
}
