// The one switch: a capsule track and a knob, for every on/off that is not a Quick settings disc (Wi-Fi and
// Bluetooth in Connections, Phone's two, a Focus kind's Do not disturb). Off, the track is a fill of the ink and
// the knob is ink; on, the track is the accent and the knob its fitted ink (Theme.accentInk), which reads on it at
// 4.5:1 in every theme. No outline: one mark per control. The knob slides (none with Reduce Motion); the colours
// fade either way. A press, Space or Enter flips it, and focus is the shared ring (FocusRing.qml).
// Inside a row that is itself the control (interactive: false), the row takes the press, the keys, the focus
// and the name, and the switch only shows the state.
import QtQuick
import "../Look"

Rectangle {
    id: sw
    property bool checked: false
    property string name: ""               // what a screen reader calls it: "Wi-Fi"
    property bool interactive: true
    signal toggled(bool checked)           // asked to change: the owner sets checked from what really happened
    function flip() { if (enabled) toggled(!checked); }

    width: Style.switchWidth; height: Style.switchHeight; radius: height / 2
    activeFocusOnTab: interactive && enabled
    opacity: enabled ? 1 : Style.textFaint
    color: checked ? Theme.accent : Theme.tint(Style.fillRest * 2 + (area.containsMouse ? Style.fillHover : 0))
    Behavior on color { ColorAnimation { duration: Style.recolor } }

    Accessible.role: Accessible.CheckBox
    Accessible.name: name
    Accessible.checkable: true
    Accessible.checked: checked
    Accessible.ignored: !interactive
    Accessible.onToggleAction: sw.flip()
    Accessible.onPressAction: sw.flip()
    Keys.onPressed: event => {
        if (event.key !== Qt.Key_Space && event.key !== Qt.Key_Return && event.key !== Qt.Key_Enter) return;
        event.accepted = true;
        if (!event.isAutoRepeat) sw.flip();
    }

    Rectangle {
        id: knob
        width: sw.height - Style.stepTight; height: width; radius: width / 2
        anchors.verticalCenter: parent.verticalCenter
        x: sw.checked ? sw.width - width - Style.stepHair : Style.stepHair
        Behavior on x { NumberAnimation { duration: Style.quick; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.easeOut } }
        color: sw.checked ? Theme.accentInk : Theme.foreground
        Behavior on color { ColorAnimation { duration: Style.recolor } }
        scale: area.pressed ? Style.press : 1
        Behavior on scale { NumberAnimation { duration: Style.quick; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.easeOut } }
    }
    FocusRing { shown: sw.interactive && sw.activeFocus && sw.enabled }
    MouseArea {
        id: area
        anchors.fill: parent
        enabled: sw.interactive
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: sw.flip()
    }
}
