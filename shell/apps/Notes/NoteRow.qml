// A note in the list: its title, under it when it was last changed and its next line, and a small pin on the
// notes kept at the top. The one that is open has the Palette's wash and the accent's rail.
import QtQuick
import "../Look"
import "../Parts"

Pressable {   // keys: Up and Down in the search field
    id: row
    property var note: ({})
    property string when: note.when ?? ""    // as the list says it: the time alone under its day's heading
    property bool current: false
    selected: current
    implicitHeight: Sizes.row
    accessibleName: (note.title ?? "") + ", " + (note.when ?? "") + (note.pinned ? ", " + Words.tr("pinned") : "")

    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: Sizes.rail
        height: parent.height * 0.5
        radius: width / 2
        color: Theme.accent
        opacity: row.current ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Style.recolor } }
    }
    Column {
        anchors.left: parent.left
        anchors.leftMargin: Sizes.inset
        anchors.right: pinMark.visible ? pinMark.left : parent.right
        anchors.rightMargin: pinMark.visible ? Style.stepItem : Sizes.inset
        anchors.verticalCenter: parent.verticalCenter
        spacing: Style.stepHair

        Label {
            width: parent.width
            text: row.note.title ?? ""
            font.pixelSize: Style.subtitle
            font.weight: row.current ? Font.DemiBold : Font.Medium
        }
        // On one baseline, whatever script the line is in: a borrowed font's line can be taller.
        Item {
            width: parent.width
            height: day.implicitHeight
            Label {
                id: day
                text: row.when
                font.pixelSize: Style.caption
                dim: Style.textDim
                width: Math.min(implicitWidth, parent.width * 0.55)
            }
            Label {
                anchors { left: day.right; leftMargin: Style.stepItem; right: parent.right; baseline: day.baseline }
                visible: text !== ""
                text: row.note.excerpt ?? ""
                font.pixelSize: Style.caption
                dim: Style.textDim
            }
        }
    }
    Icon {
        id: pinMark
        anchors.right: parent.right
        anchors.rightMargin: Sizes.inset
        anchors.verticalCenter: parent.verticalCenter
        visible: row.note.pinned === true
        name: "pin"
        color: row.current ? Theme.accent : Theme.foreground
        size: Style.iconSmall
    }
}
