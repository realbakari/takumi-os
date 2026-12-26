// Every page by its group, beside the page: the one on show in full ink over a faint wash.
import QtQuick
import "../Look"
import "../Parts"

ListView {
    id: names
    property var guide: null
    signal picked()
    readonly property var lines: (guide ? guide.groups : []).reduce((all, g) => all.concat([{ head: g.title }], g.pages), [])
    model: lines
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    bottomMargin: Style.stepBlock
    currentIndex: lines.findIndex(l => l.id === names.guide?.at)
    onCurrentIndexChanged: Qt.callLater(() => follow.row(currentIndex))
    highlightMoveDuration: 0
    Follow { id: follow; view: names }
    Fades { view: names }
    delegate: Item {
        id: line
        required property var modelData
        required property int index
        readonly property bool head: modelData.head !== undefined
        width: names.width
        height: head ? Style.sectionHeight + (index > 0 ? Style.stepGroup : 0) : Sizes.row
        Label {
            visible: line.head
            anchors { left: parent.left; leftMargin: Style.stepGroup; right: parent.right; bottom: parent.bottom; bottomMargin: Style.stepTight }
            micro: true
            text: line.modelData.head ?? ""
        }
        Pressable {
            visible: !line.head
            anchors.fill: parent
            radius: Style.slotRadius
            keyboard: !line.head
            selected: line.ListView.isCurrentItem
            accessibleName: line.modelData.title ?? ""
            onClicked: { names.guide.go(line.modelData.id); names.picked(); }
            Label {
                anchors { left: parent.left; right: parent.right; margins: Style.stepGroup; verticalCenter: parent.verticalCenter }
                text: line.modelData.title ?? ""
                font.weight: line.ListView.isCurrentItem ? Font.DemiBold : Font.Normal
                dim: line.ListView.isCurrentItem || parent.hovered ? 1 : Style.textDim
            }
        }
    }
}
