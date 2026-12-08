// The band at the top of Ask, as tall as the Core and in the surface's colour: the three pages, Ask, Routines and
// Models (Ctrl+1, Ctrl+2 and Ctrl+3), and at the right the assistant it talks to. Changing page jumps: it is done often.
import QtQuick
import "../Look"
import "../Parts"

Rectangle {
    id: header
    property string page: "ask"
    property string engine: ""
    property int waiting: 0              // routines that wait for you: said beside Routines, in amber
    signal pick(string page)
    height: AskStyle.header
    color: Theme.surface
    Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: Style.hairline; color: Theme.tint(Style.lineHair) }

    Row {
        anchors { left: parent.left; leftMargin: Style.stepGroup; verticalCenter: parent.verticalCenter }
        spacing: Style.stepTight
        Repeater {
            model: [{ id: "ask", text: Words.tr("Ask") }, { id: "routines", text: Words.tr("Routines") }, { id: "models", text: Words.tr("Models") }]
            delegate: Pressable {
                id: tab
                required property var modelData
                readonly property bool current: header.page === modelData.id
                width: tabRow.implicitWidth + Style.stepRegion
                height: AskStyle.tab
                radius: height / 2
                color: current ? Theme.tint(Style.fillCurrent) : pressed ? Theme.tint(Style.fillPressed) : hovered ? Theme.tint(Style.fillHover) : "transparent"
                accessibleName: current ? Words.tr("{page}, shown", { page: modelData.text }) : modelData.text
                Accessible.role: Accessible.PageTab
                onClicked: header.pick(modelData.id)
                Row {
                    id: tabRow
                    anchors.centerIn: parent
                    spacing: Style.stepSnug
                    Label {
                        anchors.verticalCenter: parent.verticalCenter
                        text: tab.modelData.text
                        font.weight: Font.DemiBold
                        opacity: tab.current ? 1 : Style.textDim
                    }
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: tab.modelData.id === "routines" && header.waiting > 0
                        width: Style.threadNode; height: width; radius: width / 2
                        color: Theme.waiting
                    }
                }
            }
        }
    }
    Label {
        anchors { right: parent.right; rightMargin: Style.stepBlock; verticalCenter: parent.verticalCenter }
        micro: true
        text: header.engine
    }
}
