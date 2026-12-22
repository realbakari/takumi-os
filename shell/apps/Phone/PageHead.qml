// The line over a page: what is true of it now ("11 in the camera"), and for a few seconds what the last verb said,
// red only when it went wrong. The page's one or two verbs sit at its right, given to it as children.
import QtQuick
import "../Look"
import "../Parts"

Item {
    id: head
    property var ps: null
    property string note: ""
    default property alias verbs: tail.data
    height: Sizes.head
    Label {
        anchors.left: parent.left
        anchors.right: tail.left
        anchors.rightMargin: Style.stepBlock
        anchors.verticalCenter: parent.verticalCenter
        text: head.ps && head.ps.saying ? head.ps.saying : head.note
        color: head.ps && head.ps.saying && head.ps.saidBad && !head.ps.working ? Theme.dangerText : Theme.withAlpha(Theme.foreground, Style.textDim)
        font.pixelSize: Style.body
    }
    Row {
        id: tail
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        spacing: Style.stepItem
    }
}
