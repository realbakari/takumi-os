// One surface for a deck's rows of one kind (the Wi-Fi networks, the paired devices, the outputs): its fill
// alone at the tile's corner, no outline (one mark per control), its rows (DeckRow.qml) edge to edge inside it at
// a small inset, so a lit row's corner is concentric with the surface's.
import QtQuick
import "../Look"

Rectangle {
    id: group
    default property alias rows: inner.data
    width: parent ? parent.width : 0
    implicitHeight: inner.implicitHeight + Style.stepTight * 2
    height: implicitHeight
    radius: Style.tileRadius
    color: Theme.tint(Style.fillRest)
    Column {
        id: inner
        x: Style.stepTight; y: Style.stepTight
        width: group.width - Style.stepTight * 2
    }
}
