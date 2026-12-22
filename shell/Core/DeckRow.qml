// A row in a panel (Connections, Sound, Ask and agents), in the Palette's row language: the one in use (the network you
// are on, the output that plays) has the accent's rail and wash, as the Palette's chosen row. What is in a row starts
// Style.stepGroup in, on one edge with the heading over it (DeckLabel.qml).
import QtQuick
import "../Look"
import "../Parts"

Pressable {
    id: row
    property bool current: false
    width: parent ? parent.width : 0
    radius: Style.rowRadius
    selected: false
    color: pressed ? Theme.tint(Style.fillPressed) : current ? Theme.accentTint(Style.fillSelected) : hovered ? Theme.tint(Style.fillHover) : "transparent"
    Accessible.selected: current

    RowRail { visible: row.current }
}
