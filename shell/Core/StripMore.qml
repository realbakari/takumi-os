// "+3" at an end of the strip's marks in the resting Core (Rest.qml): windows left out that way; a press goes to the
// nearest of them. Its own file: Quickshell would not load it as an inline component of Rest.qml.
import QtQuick
import "../Look"
import "../Parts"

Rectangle {
    id: more
    property Item owner: null
    property int count: 0
    property var target: null          // the nearest mark left out on this side
    anchors.verticalCenter: parent.verticalCenter
    visible: count > 0
    width: moreWord.implicitWidth + Style.space(10); height: Style.restMark; radius: Style.slotRadius
    color: moreArea.containsMouse ? Theme.tint(Style.fillHover) : "transparent"
    readonly property string hint: Words.n(count, "{n} more window this way", "{n} more windows this way")
    Accessible.role: Accessible.Button
    Accessible.name: hint
    Label { id: moreWord; anchors.centerIn: parent; text: "+" + more.count; font.pixelSize: Style.restSmall; dim: Style.textMicro }
    MouseArea {
        id: moreArea
        anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
        onContainsMouseChanged: if (more.owner) more.owner.hover(more, containsMouse)
        onClicked: if (more.target && more.owner) more.owner.niri.focusWindow(more.target.windowId)
    }
}
