// A switch with its name and what it does now, on one row: the whole row toggles it. On is the accent, the only
// place the rail spends it. The knob slides (none with Reduce Motion); its colour fades either way.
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
    Rectangle {
        id: track
        anchors.right: parent.right
        anchors.rightMargin: Style.stepGroup
        anchors.verticalCenter: parent.verticalCenter
        width: Sizes.switchWidth
        height: Sizes.switchHeight
        radius: height / 2
        color: toggle.checked ? Theme.accent : Theme.tint(Style.fillTile * 2)
        Behavior on color { ColorAnimation { duration: Style.recolor } }
        Rectangle {
            id: knob
            width: parent.height - Style.stepTight
            height: width
            radius: width / 2
            anchors.verticalCenter: parent.verticalCenter
            x: toggle.checked ? parent.width - width - Style.stepHair : Style.stepHair
            color: toggle.checked ? Theme.background : Theme.withAlpha(Theme.foreground, Style.textDim)
            Behavior on x { NumberAnimation { duration: Style.quick; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.easeOut } }
            Behavior on color { ColorAnimation { duration: Style.recolor } }
        }
    }
}
