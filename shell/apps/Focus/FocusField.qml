// A line to type into, with its hint inside while it is empty. numeric takes minutes only (1 to 480).
import QtQuick
import "../Look"
import "../Parts"

Rectangle {
    id: field
    property alias text: input.text
    property string hint: ""
    property int size: Style.body
    property int maxLength: 200
    property bool numeric: false
    property string unit: ""                 // shown after a number ("min"), dimmer
    signal accepted()
    function take() { input.forceActiveFocus(); }
    function clear() { input.text = ""; }
    implicitHeight: Sizes.field
    radius: Style.fieldRadius
    color: Theme.tint(Style.fillField)
    border.width: Style.hairline
    border.color: input.activeFocus ? Theme.accentTint(Style.rimLit) : Theme.tint(Style.lineHair)
    Behavior on border.color { ColorAnimation { duration: Style.recolor } }

    TextInput {
        id: input
        anchors.left: parent.left
        anchors.right: unitWord.left
        anchors.leftMargin: Style.space(14)
        anchors.rightMargin: Style.space(6)
        anchors.verticalCenter: parent.verticalCenter
        color: Theme.foreground
        selectionColor: Theme.accentTint(Style.fillTileOn)
        selectedTextColor: Theme.foreground
        font.family: Style.uiFamily
        font.pixelSize: field.size
        font.features: { "tnum": 1 }
        maximumLength: field.maxLength
        inputMethodHints: field.numeric ? Qt.ImhDigitsOnly : Qt.ImhNone
        clip: true
        Accessible.role: Accessible.EditableText
        Accessible.name: field.hint
        Keys.onReturnPressed: field.accepted()
        Keys.onEnterPressed: field.accepted()
        // Minutes only: digits, and never more than a working day.
        onTextChanged: {
            if (!field.numeric) return;
            const d = text.replace(/[^0-9]/g, "");
            const v = d === "" ? "" : String(Math.min(Number(d), Sizes.maxMinutes));
            if (v !== text) text = v;
        }
    }
    Label {
        anchors.left: input.left
        anchors.right: input.right
        anchors.verticalCenter: parent.verticalCenter
        visible: input.text === ""
        text: field.hint
        font.pixelSize: field.size
        dim: Style.textFaint
    }
    Label {
        id: unitWord
        anchors.right: parent.right
        anchors.rightMargin: field.unit !== "" ? Style.space(14) : 0
        anchors.verticalCenter: parent.verticalCenter
        width: field.unit !== "" ? implicitWidth : 0
        visible: field.unit !== ""
        text: field.unit
        font.pixelSize: Style.caption
        dim: Style.textDim
    }
}
