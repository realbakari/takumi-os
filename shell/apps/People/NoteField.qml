// A person's notes, under their small label: one paragraph to type into, which wraps and grows with what is
// written. A line cannot be broken here, so a note that has several lines (from a vCard) shows a pilcrow between
// them, and a pilcrow kept or typed is a line break again when it is saved (PersonEditor). Return says accepted.
import QtQuick
import QtQuick.Window
import "../Look"
import "../Parts"

Column {
    id: field
    property alias text: input.text
    property string label: ""
    property string hint: ""
    readonly property bool active: input.activeFocus
    signal accepted()
    function take() { input.forceActiveFocus(); }
    spacing: Style.stepSnug

    Label {
        visible: field.label !== ""
        width: parent.width
        micro: true
        text: field.label
    }
    Rectangle {
        width: parent.width
        height: Math.max(Sizes.noteLines, input.contentHeight + Style.stepGroup * 2)
        radius: Style.fieldRadius
        color: Theme.tint(Style.fillField)
        border.width: Style.hairline
        border.color: input.activeFocus && Window.active ? Theme.accentTint(Style.rimLit) : Theme.tint(Style.lineHair)
        Behavior on border.color { ColorAnimation { duration: Style.recolor } }

        TextInput {
            id: input
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: Style.stepGroup + Style.stepHair      // as TypeBox's
            anchors.rightMargin: Style.stepGroup + Style.stepHair
            anchors.topMargin: Style.stepGroup
            color: Theme.foreground
            selectionColor: Theme.accentTint(Style.fillTileOn)
            selectedTextColor: Theme.foreground
            selectByMouse: true
            activeFocusOnTab: true
            wrapMode: TextInput.Wrap
            font.family: Style.uiFamily
            font.pixelSize: Style.body
            maximumLength: 4000
            cursorDelegate: Rectangle { width: Style.stepHair; color: Theme.accent; visible: input.cursorVisible }
            Accessible.role: Accessible.EditableText
            Accessible.name: field.label !== "" ? field.label : field.hint
            Keys.onReturnPressed: field.accepted()
            Keys.onEnterPressed: field.accepted()
        }
        Label {
            anchors.left: input.left
            anchors.right: input.right
            anchors.top: input.top
            visible: input.text === ""
            text: field.hint
            dim: Style.textFaint
        }
    }
}
