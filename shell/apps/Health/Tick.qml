// A choice that is on or off, with its words: a small box that holds a check while on. Grey, not the accent: it is a
// choice, not a place to look.
import QtQuick
import "../Look"
import "../Parts"

Item {
    id: tick
    property bool checked: false
    property string text: ""
    property string detail: ""
    signal toggled()
    implicitHeight: Math.max(Sizes.check, words.implicitHeight) + Style.stepSnug * 2
    implicitWidth: Sizes.check + Style.stepItem + words.implicitWidth
    Accessible.role: Accessible.CheckBox
    Accessible.name: text + (detail ? ". " + detail : "")
    Accessible.checked: checked
    Accessible.onToggleAction: tick.toggled()
    Accessible.onPressAction: tick.toggled()

    Rectangle {
        id: box
        anchors { left: parent.left; top: parent.top; topMargin: Style.stepSnug }
        width: Sizes.check; height: width
        radius: Style.slotRadius / 2
        color: tick.checked ? Theme.tint(Style.fillSelected) : "transparent"
        border.width: Style.hairline
        border.color: Theme.tint(Style.textFaint)
        Icon {
            anchors.centerIn: parent
            name: "check"
            size: parent.width - Style.stepTight
            color: Theme.foreground
            opacity: tick.checked ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Style.fade } }
        }
    }
    Column {
        id: words
        anchors { left: box.right; leftMargin: Style.stepItem; right: parent.right; top: parent.top; topMargin: Style.stepSnug }
        spacing: Style.stepHair
        Label { width: parent.width; text: tick.text; font.pixelSize: Style.body; wrapMode: Text.WordWrap; elide: Text.ElideNone }
        Label { width: parent.width; visible: tick.detail !== ""; text: tick.detail; font.pixelSize: Style.caption; dim: Style.textDim; wrapMode: Text.WordWrap; elide: Text.ElideNone }
    }
    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: tick.toggled() }
}
