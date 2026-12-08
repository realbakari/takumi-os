// A conversation in the list: who, the last thing said (yours begins "You:"), and when, in tabular figures. One not
// yet read has its name in the heavier weight and the accent's dot; a text that failed to send says so in red.
import QtQuick
import "../Look"
import "../Parts"

Pressable {
    id: row
    property var thread: ({})
    property string when: ""
    readonly property bool unread: !thread.read && !thread.mine
    height: Sizes.threadRow
    accessibleName: (thread.who || "") + ". " + (thread.last || "") + ". " + when

    Rectangle {
        visible: row.unread
        anchors.left: parent.left
        anchors.leftMargin: Style.stepSnug
        anchors.verticalCenter: parent.verticalCenter
        width: Style.stepSnug; height: width; radius: width / 2
        color: Theme.accent
    }
    Column {
        anchors.left: parent.left
        anchors.leftMargin: Style.stepGroup + Style.stepTight
        anchors.right: parent.right
        anchors.rightMargin: Style.stepGroup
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
                dim: Style.textFaint
                font.pixelSize: Style.caption
            }
        }
        Label {
            width: parent.width
            text: row.thread.failed ? Words.tr("Not sent: {text}", { text: row.thread.last || "" })
                : (row.thread.mine ? Words.tr("You: {text}", { text: row.thread.last || (row.thread.attachments > 0 ? Words.tr("A picture") : "") }) : (row.thread.last || (row.thread.attachments > 0 ? Words.tr("A picture") : "")))
            color: row.thread.failed ? Theme.danger : Theme.withAlpha(Theme.foreground, Style.textDim)
            font.pixelSize: Style.body
            maximumLineCount: 1
        }
    }
}
