// A switch with its name and what it does now, on one row: the whole row toggles it, from the pointer or, as a Tab
// stop with the focus ring, Space and Enter. The switch is the shell's one (Parts/Switch.qml): on is the accent, the
// only place the rail spends it.
import QtQuick
import "../Look"
import "../Parts"

Pressable {
    id: toggle
    property bool checked: false
    property string title: ""
    property string detail: ""
    signal toggled(bool checked)
    height: Math.max(Style.rowHeight, words.implicitHeight + Style.stepGroup * 2)
    accessibleName: checked ? Words.tr("{name}, on", { name: title }) : Words.tr("{name}, off", { name: title })
    Accessible.role: Accessible.CheckBox
    Accessible.checked: checked
    Accessible.checkable: true
    Accessible.onToggleAction: toggled(!checked)
    keyboard: true
    onClicked: toggled(!checked)

    Column {
        id: words
        anchors.left: parent.left
        anchors.leftMargin: Style.stepGroup
        anchors.right: track.left
        anchors.rightMargin: Style.stepGroup
        anchors.verticalCenter: parent.verticalCenter
        spacing: Style.stepHair
        Label { width: parent.width; text: toggle.title; font.pixelSize: Style.body; wrapMode: Text.Wrap; maximumLineCount: 2 }
        Label {
            width: parent.width
            visible: text !== ""
            text: toggle.detail
            dim: Style.textFaint
            font.pixelSize: Style.caption
            wrapMode: Text.Wrap
            maximumLineCount: 3
        }
    }
    // The shell's one switch (Parts/Switch.qml), showing the state: the row is the control, so it takes the press,
    // the keys and the name.
    Switch {
        id: track
        anchors.right: parent.right
        anchors.rightMargin: Style.stepGroup
        anchors.verticalCenter: parent.verticalCenter
        interactive: false
        checked: toggle.checked
    }
}
