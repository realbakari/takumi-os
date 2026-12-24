// A fader: a line as full as the level, and a handle to drag along it. While it is dragged it shows where it
// would be set; letting go sets it, once (`moved`), so the sound server is asked one thing and not fifty. The
// arrows move it five at a time when it has the keys. Muted, the line is empty and the handle hollow.
import QtQuick
import "../Look"

Item {
    id: fader
    property int value: 0              // 0 to 100, as it is
    property bool muted: false
    property string name: ""           // what a screen reader calls it
    readonly property bool dragging: grip.pressed
    // Audio reads are asynchronous. Repeated keys must advance from the last
    // requested level and release must not jump back while the change settles.
    property int requested: -1
    property var targetSerial: null
    onTargetSerialChanged: if (requested >= 0) settle.stop()
    readonly property int shown: grip.pressed ? grip.at : requested >= 0 ? requested : value
    onValueChanged: if (value === requested) settle.stop()
    Timer { id: settle; interval: Sizes.every; onRunningChanged: if (!running) fader.requested = -1 }
    function setLevel(level) {
        settle.restart();
        requested = level;
        moved(level);
    }
    signal moved(int level)
    implicitHeight: Sizes.faderHit
    activeFocusOnTab: true
    Accessible.role: Accessible.Slider
    Accessible.name: name
    Accessible.description: Words.percent(shown)
    Accessible.onDecreaseAction: adjust(-5)
    Accessible.onIncreaseAction: adjust(5)
    function adjust(step) { setLevel(Math.max(0, Math.min(100, shown + step))); }
    Keys.onLeftPressed: event => adjust(event.modifiers & Qt.ShiftModifier ? -1 : -5)
    Keys.onRightPressed: event => adjust(event.modifiers & Qt.ShiftModifier ? 1 : 5)
    Keys.onPressed: event => {
        if (event.key === Qt.Key_Home) setLevel(0);
        else if (event.key === Qt.Key_End) setLevel(100);
        else return;
        event.accepted = true;
    }

    Rectangle {
        id: line
        anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter }
        height: Sizes.track
        radius: height / 2
        color: Theme.tint(Style.lineHair)
        Rectangle {
            width: fader.muted ? 0 : Math.round(parent.width * fader.shown / 100)
            height: parent.height
            radius: parent.radius
            color: Theme.withAlpha(Theme.foreground, fader.activeFocus || grip.containsMouse ? 1 : Style.textDim)
        }
    }
    Rectangle {
        x: Math.round((fader.width - width) * fader.shown / 100)
        anchors.verticalCenter: parent.verticalCenter
        width: Sizes.knobWide; height: Sizes.knob
        radius: width / 2
        color: fader.activeFocus ? Theme.accent : fader.muted ? Theme.background : Theme.foreground
        border.width: fader.muted ? Style.hairline : 0
        border.color: Theme.withAlpha(Theme.foreground, Style.textDim)
        scale: grip.pressed && !Style.reduceMotion ? 1.2 : 1
        Behavior on scale { NumberAnimation { duration: Style.quick; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.easeOut } }
    }
    MouseArea {
        id: grip
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.SizeHorCursor
        property int at: 0
        function place(x) { at = Math.max(0, Math.min(100, Math.round(100 * x / Math.max(1, width)))); }
        onPressed: mouse => { fader.forceActiveFocus(); place(mouse.x); }
        onPositionChanged: mouse => { if (pressed) place(mouse.x); }
        onReleased: fader.setLevel(at)
    }
}
