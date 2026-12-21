// A choice that is on or off, with its words: the one check box (CheckBox.qml) and a line or two beside it. The
// whole row toggles it, from the pointer or, as a Tab stop with the shared focus ring, Space and Enter. Locked, it
// says why in its words and does not change. A screen reader hears it as a check box with its words.
import QtQuick
import "../Look"

Item {
    id: check
    property bool checked: false
    property bool locked: false
    property string text: ""
    property string detail: ""
    property bool firstLine: false         // the box beside the first line, not the middle, for long words
    signal toggled()
    function flip() { if (!locked && enabled) toggled(); }
    implicitHeight: Math.max(Style.checkBox, words.implicitHeight) + Style.stepSnug * 2
    implicitWidth: Style.checkBox + Style.stepItem + words.implicitWidth
    activeFocusOnTab: !locked && enabled
    Accessible.role: Accessible.CheckBox
    Accessible.name: text + (detail ? ". " + detail : "")
    Accessible.checkable: true
    Accessible.checked: checked
    Accessible.onToggleAction: check.flip()
    Accessible.onPressAction: check.flip()
    Keys.onPressed: event => {
        if (event.key !== Qt.Key_Space && event.key !== Qt.Key_Return && event.key !== Qt.Key_Enter) return;
        event.accepted = true;
        if (!event.isAutoRepeat) check.flip();
    }
    // Round like a row, with a little room round the words, so the ring never cuts close to the letters.
    FocusRing { shown: check.activeFocus && !check.locked; targetRadius: Style.slotRadius; anchors.margins: -Style.stepTight }

    CheckBox {
        id: box
        anchors.verticalCenter: check.firstLine ? undefined : parent.verticalCenter
        y: check.firstLine ? Style.stepSnug + Math.max(0, (first.implicitHeight - height) / 2) : 0
        checked: check.checked
        locked: check.locked
        hot: area.containsMouse
    }
    Column {
        id: words
        anchors { left: box.right; leftMargin: Style.stepItem; right: parent.right }
        anchors.verticalCenter: check.firstLine ? undefined : parent.verticalCenter
        y: check.firstLine ? Style.stepSnug : 0
        spacing: Style.stepHair
        Label {
            id: first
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
            dim: Style.textDim
            wrapMode: Text.WordWrap
            elide: Text.ElideNone
        }
    }
    MouseArea {
        id: area
        anchors.fill: parent
        enabled: !check.locked
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: check.flip()
    }
}
