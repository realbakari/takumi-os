// A table in the list: its name, then its day and what it is about. The open one is washed and has the rail.
import QtQuick
import "../Look"
import "../Parts"

Pressable {   // keys: the arrows in the field above, then Enter
    id: row
    property var table: ({})
    property string when: ""
    property bool current: false
    signal menu()
    onRightClicked: menu()
    selected: current
    asks: true
    implicitHeight: Sizes.listRow
    accessibleName: (table.name ?? "") + ", " + when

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
        anchors { left: parent.left; right: parent.right; leftMargin: Sizes.inset; rightMargin: Sizes.inset; verticalCenter: parent.verticalCenter }
        spacing: Style.stepHair
        Label {
            width: parent.width
            text: row.table.name ?? ""
            font.weight: row.current ? Font.DemiBold : Font.Medium
        }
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
                text: row.table.problem ? Words.tr(row.table.problem.say, row.table.problem.with) : row.table.excerpt ?? ""
                font.pixelSize: Style.caption
                dim: Style.textDim
            }
        }
    }
}
