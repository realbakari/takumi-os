// A choice that is on or off, with its words: a small box that holds a check while on. Grey, not the accent:
// several on at once must not become a row of colour. Locked, it says why in its words and does not change.
import QtQuick
import "../Look"
import "../Parts"

Item {
    id: check
    property bool checked: false
    property bool locked: false
    property string text: ""
    property string detail: ""
    signal toggled()
    implicitHeight: Math.max(AskStyle.check, words.implicitHeight) + Style.stepSnug * 2
    implicitWidth: AskStyle.check + Style.stepItem + words.implicitWidth
    Accessible.role: Accessible.CheckBox
    Accessible.name: text + (detail ? ". " + detail : "")
    Accessible.checked: checked
    Accessible.onToggleAction: if (!locked) check.toggled()
    Accessible.onPressAction: if (!locked) check.toggled()

    Rectangle {
        id: box
        anchors.verticalCenter: parent.verticalCenter
        width: AskStyle.check; height: width
        radius: Style.slotRadius / 2
        color: check.checked ? Theme.tint(Style.fillSelected) : "transparent"
        border.width: Style.hairline
        border.color: Theme.tint(check.locked ? Style.lineHair : Style.textFaint)
        Behavior on color { ColorAnimation { duration: Style.recolor } }
        Icon {
            visible: GraphicsInfo.api !== GraphicsInfo.Software || AskStyle.insideViewport(this)
            anchors.centerIn: parent
            name: "check"
            size: parent.width - Style.stepTight
            color: Theme.withAlpha(Theme.foreground, check.locked ? Style.textMicro : 1)
            opacity: check.checked ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Style.fade } }
        }
    }
    Column {
        id: words
        anchors { left: box.right; leftMargin: Style.stepItem; right: parent.right; verticalCenter: parent.verticalCenter }
        Label {
            width: parent.width
            text: check.text
            font.pixelSize: Style.body
            dim: check.locked ? Style.textDim : 1
            wrapMode: Text.WordWrap
            elide: Text.ElideNone
        }
        Label {
            width: parent.width
            visible: check.detail !== ""
            text: check.detail
            font.pixelSize: Style.caption
            dim: Style.textMicro
            wrapMode: Text.WordWrap
            elide: Text.ElideNone
        }
    }
    MouseArea {
        anchors.fill: parent
        enabled: !check.locked
        cursorShape: Qt.PointingHandCursor
        onClicked: check.toggled()
    }
}
