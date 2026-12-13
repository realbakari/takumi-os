// A field in Move in: the accent's rim while you type in it, red when what was typed was wrong, its name while
// it is empty. A password shows dots unless Show is pressed.
import QtQuick
import "../Look"
import "../Parts"

Rectangle {
    id: field
    property alias text: input.text
    property alias input: input
    property string hint: ""
    property bool secret: false
    property bool reveal: false
    property bool wrong: false
    signal corrected()
    implicitHeight: Style.space(44)
    width: parent ? parent.width : implicitWidth
    height: implicitHeight
    radius: Style.fieldRadius
    color: Theme.tint(Style.fillField)
    border.width: 1
    border.color: wrong ? Theme.danger : input.activeFocus ? Theme.accentTint(Style.rimLit) : Theme.tint(Style.lineHair)
    Behavior on border.color { ColorAnimation { duration: Style.recolor } }
    function clear() { reveal = false; input.text = ""; wrong = false; }
    function reject() { clear(); wrong = true; input.forceActiveFocus(); }

    TextInput {
        id: input
        anchors.left: parent.left
        anchors.leftMargin: Style.stepBlock
        anchors.right: show.visible ? show.left : parent.right
        anchors.rightMargin: Style.stepGroup
        anchors.verticalCenter: parent.verticalCenter
        echoMode: field.secret && !field.reveal ? TextInput.Password : TextInput.Normal
        passwordCharacter: "•"
        color: Theme.foreground
        font.family: field.secret && field.reveal ? Style.monoFamily : Style.uiFamily
        font.pixelSize: Style.subtitle
        font.weight: Font.Medium
        selectionColor: Theme.accentTint(Style.fillTileOn)
        selectedTextColor: Theme.foreground
        cursorDelegate: Rectangle { width: 2; color: Theme.accent; visible: input.cursorVisible }
        clip: true
        activeFocusOnTab: true
        Accessible.role: Accessible.EditableText
        Accessible.name: field.hint
        Accessible.passwordEdit: field.secret
        onTextEdited: { if (field.wrong) field.corrected(); field.wrong = false; }
        Label {
            anchors.fill: parent
            anchors.leftMargin: input.activeFocus ? Style.stepTight : 0
            text: field.hint
            dim: Style.textFaint
            visible: !input.text && !input.preeditText
            font.pixelSize: input.font.pixelSize
            font.weight: Font.Normal
        }
    }
    Label {
        id: show
        visible: field.secret
        anchors.right: parent.right
        anchors.rightMargin: Style.stepBlock
        anchors.verticalCenter: parent.verticalCenter
        text: field.reveal ? Words.tr("Hide") : Words.tr("Show")
        dim: Style.textDim
        font.pixelSize: Style.caption
        font.weight: Font.DemiBold
        Accessible.role: Accessible.Button
        Accessible.name: field.reveal ? Words.tr("Hide the password") : Words.tr("Show the password")
        Accessible.onPressAction: field.reveal = !field.reveal
        MouseArea { anchors.fill: parent; anchors.margins: -Style.stepItem; cursorShape: Qt.PointingHandCursor; onClicked: field.reveal = !field.reveal }
    }
    MouseArea { anchors.fill: parent; z: -1; cursorShape: Qt.IBeamCursor; onPressed: input.forceActiveFocus() }
}
