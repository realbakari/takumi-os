// A section's name over its page, with what is quietly true of it at the right (a count, a note).
import QtQuick
import "../Look"
import "../Parts"

Item {
    id: head
    property string title: ""
    property string note: ""
    height: Style.space(40)
    Label {
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        text: head.title
        font.pixelSize: Style.heading
        font.weight: Font.DemiBold
    }
    Label {
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        visible: text !== ""
        text: head.note
        dim: Style.textFaint
        font.pixelSize: Style.caption
    }
}
