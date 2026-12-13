// A line to type into, under its small label when it has one, with its hint inside while it is empty. Return says
// accepted; the up and down arrows say moved, for the search field to walk the list with.
import QtQuick
import "../Look"
import "../Parts"

Column {
    id: field
    property alias text: input.text
    property string label: ""
    property string hint: ""
    property int maxLength: 200
    readonly property bool active: input.activeFocus
    signal accepted()
    signal moved(int by)
    function take() { input.forceActiveFocus(); }
    function clear() { input.text = ""; }
    spacing: Style.stepSnug

    Label {
        visible: field.label !== ""
        width: parent.width
        micro: true
        text: field.label
    }
    Rectangle {
        width: parent.width
        height: Sizes.field
        radius: Style.fieldRadius
        color: Theme.tint(Style.fillField)
        border.width: Style.hairline
        border.color: input.activeFocus ? Theme.accentTint(Style.rimLit) : Theme.tint(Style.lineHair)
        Behavior on border.color { ColorAnimation { duration: Style.recolor } }

        TextInput {
            id: input
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: Sizes.inset
            anchors.rightMargin: Sizes.inset
            anchors.verticalCenter: parent.verticalCenter
            color: Theme.foreground
            selectionColor: Theme.accentTint(Style.fillTileOn)
            selectedTextColor: Theme.foreground
            selectByMouse: true
            activeFocusOnTab: true
            font.family: Style.uiFamily
            font.pixelSize: Style.body
            font.features: { "tnum": 1 }
            maximumLength: field.maxLength
            clip: true
            Accessible.role: Accessible.EditableText
            Accessible.name: field.label !== "" ? field.label : field.hint
            Keys.onReturnPressed: field.accepted()
            Keys.onEnterPressed: field.accepted()
            Keys.onUpPressed: field.moved(-1)
            Keys.onDownPressed: field.moved(1)
        }
        Label {
            anchors.left: input.left
            anchors.right: input.right
            anchors.verticalCenter: parent.verticalCenter
            visible: input.text === ""
            text: field.hint
            dim: Style.textFaint
        }
    }
}
