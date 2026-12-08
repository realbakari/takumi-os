// One thing known of a person: its small label, what it says under it, and at the right the verbs that act on it
// ("Copy", "Write"). What it says wraps; the verbs keep their place.
import QtQuick
import "../Look"
import "../Parts"

Item {
    id: fact
    property string label: ""
    property string value: ""
    default property alias verbs: verbRow.data
    width: parent ? parent.width : 0
    implicitHeight: Math.max(words.implicitHeight, verbRow.implicitHeight)

    Column {
        id: words
        anchors.left: parent.left
        anchors.right: verbRow.left
        anchors.rightMargin: verbRow.width > 0 ? Style.stepGroup : 0
        anchors.verticalCenter: parent.verticalCenter
        spacing: Style.stepHair
        Label {
            width: parent.width
            micro: true
            text: fact.label
        }
        Label {
            width: parent.width
            text: fact.value
            wrapMode: Text.Wrap
            elide: Text.ElideNone
        }
    }
    Row {
        id: verbRow
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        spacing: Style.stepSnug
    }
}
