// A line to type on, under its small label when it has one, with what belongs there said faintly until you do.
// Return says accepted. large: the one line a page is for.
import QtQuick
import "../Look"
import "../Parts"

Item {
    id: field
    property alias text: input.text
    property string label: ""
    property string hint: ""
    property bool large: false
    property int maxLength: 200
    readonly property bool active: input.activeFocus
    signal accepted()
    function take() { input.forceActiveFocus(); }
    implicitHeight: (label !== "" ? cap.implicitHeight : 0) + Sizes.fieldHeight

    Label {
        id: cap
        visible: field.label !== ""
        width: parent.width
        micro: true
        text: field.label
    }
    Item {
        anchors.bottom: parent.bottom
        width: parent.width
        height: Sizes.fieldHeight

        Text {
            anchors.left: parent.left; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
            visible: input.text === ""
            text: field.hint
            color: Theme.withAlpha(Theme.foreground, Style.textFaint)
            elide: Text.ElideRight
            font.family: Style.uiFamily
            font.pixelSize: field.large ? Style.title : Style.body
        }
        TextInput {
            id: input
            anchors.left: parent.left; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
            enabled: field.visible
            clip: true
            color: Theme.foreground
            selectionColor: Theme.accentTint(Style.fillTileOn)
            selectedTextColor: Theme.foreground
            selectByMouse: true
            activeFocusOnTab: true
            maximumLength: field.maxLength
            font.family: Style.uiFamily
            font.pixelSize: field.large ? Style.title : Style.body
            font.features: { "tnum": 1 }
            Accessible.role: Accessible.EditableText
            Accessible.name: field.label !== "" ? field.label : field.hint
            onAccepted: field.accepted()
        }
        Rectangle {
            anchors.bottom: parent.bottom
            width: parent.width; height: Style.hairline
            color: input.activeFocus ? Theme.accent : Theme.tint(Style.lineHair)
            Behavior on color { ColorAnimation { duration: Style.recolor } }
        }
    }
}
