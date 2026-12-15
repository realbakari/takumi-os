// A line to type on, with what belongs there said faintly until you do, and a rim that takes the
// accent while it has the keys. Return says accepted; the up and down arrows say moved, for walking the list.
import QtQuick
import "../Look"
import "../Parts"

Item {
    id: field
    property alias text: input.text
    property string hint: ""
    readonly property bool active: input.activeFocus
    signal accepted()
    signal moved(int by)
    function take() { input.forceActiveFocus(); }
    function clear() { input.text = ""; }
    implicitHeight: Sizes.field

    Rectangle {
        anchors.fill: parent
        radius: Style.fieldRadius
        color: input.activeFocus ? Theme.accentTint(Style.fillHover) : Theme.tint(Style.fillHover)
        border.width: Style.hairline
        border.color: input.activeFocus ? Theme.accent : Theme.tint(Style.lineHair)
        Behavior on border.color { ColorAnimation { duration: Style.recolor } }
        MouseArea { anchors.fill: parent; cursorShape: Qt.IBeamCursor; onClicked: field.take() }
    }
    Label {
        anchors.left: parent.left
        anchors.leftMargin: Sizes.inset
        anchors.right: parent.right
        anchors.rightMargin: Sizes.inset
        anchors.verticalCenter: parent.verticalCenter
        visible: input.text === ""
        text: field.hint
        dim: Style.textDim
    }
    // Clipped a little outside where its words start, so a letter that reaches left of its box is drawn whole.
    TextInput {
        id: input
        anchors.left: parent.left
        anchors.leftMargin: Sizes.inset - Style.stepTight
        anchors.right: parent.right
        anchors.rightMargin: Sizes.inset - Style.stepTight
        anchors.verticalCenter: parent.verticalCenter
        leftPadding: Style.stepTight
        rightPadding: Style.stepTight
        clip: true
        color: Theme.foreground
        selectionColor: Theme.accentTint(Style.fillTileOn)
        selectedTextColor: Theme.foreground
        selectByMouse: true
        font.family: Style.uiFamily
        font.pixelSize: Style.body
        maximumLength: 200
        Accessible.role: Accessible.EditableText
        Accessible.name: field.hint
        Keys.onReturnPressed: field.accepted()
        Keys.onEnterPressed: field.accepted()
        Keys.onUpPressed: field.moved(-1)
        Keys.onDownPressed: field.moved(1)
    }
}
