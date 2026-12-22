// A notification the phone shows now: its app, what it says, and Dismiss, which takes it off the phone too. One the
// phone keeps (a call, music playing) has no Dismiss: it says the phone keeps it.
import QtQuick
import "../Look"
import "../Parts"

Pressable {   // keys: Up and Down, Delete
    id: row
    property var note: ({})
    signal dismissed()
    height: Math.max(Sizes.noteRow, words.implicitHeight + Style.stepGroup * 2)
    accessibleName: (note.app || "") + ". " + (note.title || "") + ". " + (note.text || "")

    Column {
        id: words
        anchors.left: parent.left
        anchors.leftMargin: Style.stepItem
        anchors.right: tail.left
        anchors.rightMargin: Style.stepGroup
        anchors.verticalCenter: parent.verticalCenter
        spacing: Style.stepHair
        Label {
            width: parent.width
            visible: (row.note.app || "") !== "" && row.note.app !== row.note.title
            text: row.note.app || ""
            micro: true
        }
        Label {
            width: parent.width
            text: row.note.title || ""
            font.pixelSize: Style.subtitle
        }
        Label {
            width: parent.width
            visible: text !== ""
            text: row.note.text || ""
            dim: Style.textDim
            font.pixelSize: Style.body
            wrapMode: Text.Wrap
            maximumLineCount: 3
        }
    }
    Item {
        id: tail
        anchors.right: parent.right
        anchors.rightMargin: Style.stepItem
        anchors.verticalCenter: parent.verticalCenter
        width: row.note.dismissable ? dismiss.width : kept.implicitWidth
        height: Sizes.button
        Button {
            id: dismiss
            visible: !!row.note.dismissable
            text: Words.tr("Dismiss")
            onClicked: row.dismissed()
        }
        Label {
            id: kept
            visible: !row.note.dismissable
            anchors.verticalCenter: parent.verticalCenter
            text: Words.tr("The phone keeps it")
            dim: Style.textDim
            font.pixelSize: Style.caption
        }
    }
}
