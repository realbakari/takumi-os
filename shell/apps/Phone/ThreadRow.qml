// A conversation in the list: who, the last thing said (yours begins "You:"), and when, in tabular figures. One not
// yet read has its name in the heavier weight and the accent's dot; a text that failed to send says so in red.
import QtQuick
import "../Look"
import "../Parts"

Pressable {   // keys: Up and Down, Enter
    id: row
    property var thread: ({})
    property string when: ""
    readonly property bool unread: !thread.read && !thread.mine
    readonly property string said: thread.last || (thread.attachments > 0 ? Words.tr("A picture") : "")
    height: Sizes.threadRow
    accessibleName: (thread.who || "") + ". " + (thread.last || "") + ". " + when

    Column {
        anchors.left: parent.left
        anchors.leftMargin: Style.stepItem
        anchors.right: parent.right
        anchors.rightMargin: Style.stepItem
        anchors.verticalCenter: parent.verticalCenter
        spacing: Style.stepHair
        Item {
            width: parent.width
            height: who.implicitHeight
            Label {
                id: who
                anchors.left: parent.left
                anchors.right: stamp.left
                anchors.rightMargin: Style.stepItem
                text: row.thread.who || Words.tr("Someone")
                font.pixelSize: Style.subtitle
                font.weight: row.unread ? Font.DemiBold : Font.Medium
            }
            Label {
                id: stamp
                anchors.right: parent.right
                anchors.verticalCenter: who.verticalCenter
                text: row.when
                dim: Style.textDim
                font.pixelSize: Style.caption
            }
        }
        Item {
            width: parent.width
            height: last.implicitHeight
            Label {
                id: last
                anchors { left: parent.left; right: parent.right; rightMargin: row.unread ? Style.stepBlock : 0 }
                text: row.thread.failed ? Words.tr("Not sent: {text}", { text: row.said }) : row.thread.mine ? Words.tr("You: {text}", { text: row.said }) : row.said
                color: row.thread.failed ? Theme.dangerText : Theme.withAlpha(Theme.foreground, Style.textDim)
                font.pixelSize: Style.body
                maximumLineCount: 1
            }
            // Not yet read: the accent's dot, under the time
            Rectangle {
                visible: row.unread
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                width: Style.stepItem; height: width; radius: width / 2
                color: Theme.accent
            }
        }
    }
}
