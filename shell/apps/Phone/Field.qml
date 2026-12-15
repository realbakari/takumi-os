// One line to type into: a faint well with its hint until something is typed. Enter hands the words over
// (submitted); the field is emptied by whoever took them.
import QtQuick
import "../Look"
import "../Parts"

Rectangle {
    id: field
    property alias input: entry
    property alias value: entry.text
    property string hint: ""
    signal submitted(string words)
    height: Sizes.field
    radius: Style.fieldRadius
    color: Theme.tint(Style.fillField)
    border.width: entry.activeFocus ? 1 : 0
    border.color: Theme.withAlpha(Theme.accent, 0.6)
    function take() { entry.forceActiveFocus(); }

    TextInput {
        id: entry
        anchors.left: parent.left
        anchors.leftMargin: Style.stepBlock
        anchors.right: parent.right
        anchors.rightMargin: Style.stepBlock
        anchors.verticalCenter: parent.verticalCenter
        color: Theme.foreground
        selectionColor: Theme.accentTint(Style.fillTileOn)
        selectedTextColor: Theme.foreground
        font.family: Style.uiFamily
        font.pixelSize: Style.body
        clip: true
        activeFocusOnTab: true
        Accessible.role: Accessible.EditableText
        Accessible.name: field.hint
        Keys.onReturnPressed: event => { if (!event.isAutoRepeat) field.submitted(entry.text); }
        Keys.onEnterPressed: event => { if (!event.isAutoRepeat) field.submitted(entry.text); }
    }
    Label {
        anchors.left: entry.left
        anchors.right: entry.right
        anchors.verticalCenter: parent.verticalCenter
        visible: entry.text === ""
        text: field.hint
        dim: Style.textFaint
        font.pixelSize: Style.body
    }
}
