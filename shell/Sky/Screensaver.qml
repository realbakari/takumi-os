// The screensaver: a minute before the screen locks, the sky comes over every window with the time and the date
// in it, the way the Lock draws them, without a field (takumi power idle asks for it; takumi switch screensaver
// turns it off, or shows it now). Any key, press or movement of the pointer takes it away, and it never locks:
// the Lock does that a minute later. It comes in slowly, by opacity alone, so Reduce Motion keeps it; it goes
// quickly. Its date is written the way the person's language writes it. The clock moves a few pixels each minute so nothing stays lit in one place. See docs/power.md.
import QtQuick
import Quickshell
import Quickshell.Wayland
import "../Look"
import "../Parts"
import "../Look/Dates.js" as Dates

PanelWindow {
    id: win
    property bool shown: false             // shell.qml: asked for and not yet taken away
    property var poll: null
    signal dismissed()
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    visible: shown || veil.opacity > 0
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "takumi-screensaver"
    WlrLayershell.keyboardFocus: shown ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    SystemClock { id: clock; precision: SystemClock.Minutes }
    // The weekday, day and month as the person's language writes them (Dates.js).
    readonly property string dayFormat: Dates.dayMonth(Words.locale.dateFormat(Locale.LongFormat))

    Item {
        id: veil
        anchors.fill: parent
        opacity: win.shown ? 1 : 0
        // In slowly, as a theme changes (retint), decelerating; out at once, as anything leaving (calmFade). Both
        // are opacity alone, so Reduce Motion keeps them, and neither eases in. Which way it goes is read from where the
        // opacity is going: win.shown would still hold its last time and curve when the fade starts.
        Behavior on opacity {
            id: fade
            NumberAnimation {
                duration: fade.targetValue > 0 ? Style.retint : Style.calmFade
                easing.type: Easing.BezierSpline; easing.bezierCurve: fade.targetValue > 0 ? Style.easeEnter : Style.easeExit
            }
        }
        focus: win.shown
        Keys.onPressed: event => { event.accepted = true; win.dismissed(); }

        SkyCanvas { id: sky; anchors.fill: parent; poll: win.poll; measured: win.visible; alive: win.visible }
        // Over a picture the light goes down, evenly, as far as the time and the date need to read (as on the Lock).
        Rectangle {
            anchors.fill: parent
            color: Theme.background
            opacity: !face.photo ? 0 : Math.max(sky.hazeAt(face.x, face.y, face.width, time.height, 1, 3), sky.hazeAt(face.x, face.y + time.height, face.width, face.height - time.height, 1))
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: Style.retint } }
        }

        Column {
            id: face
            readonly property bool photo: sky.probed && sky.targetWallpaper !== ""
            // In the sky: above the ridges the painting drew, or over the line where a picture's day runs (SkyCanvas.dayLine).
            readonly property real room: sky.ridgeTop > 0 ? sky.ridgeTop : sky.dayLine
            readonly property int drift: (clock.date.getMinutes() % 9) - 4
            x: (win.width - width) / 2 + drift * Style.space(4)
            y: Math.max(Style.space(28), (room - height) / 2) + drift * Style.space(2)
            spacing: Style.space(10)
            Item {
                anchors.horizontalCenter: parent.horizontalCenter
                width: time.implicitWidth; height: time.implicitHeight
                Label {
                    id: time
                    readonly property real size: Math.min(Style.space(150), win.height * 0.15)
                    text: Style.formatLockTime(clock.date)
                    font.pixelSize: size
                    font.weight: Font.Light
                    tracked: false; font.letterSpacing: size * Style.displayTracking
                    elide: Text.ElideNone
                }
                Label {
                    visible: Style.formatMeridiem(clock.date) !== ""
                    anchors { left: time.right; leftMargin: Style.space(8); baseline: time.baseline }
                    text: Style.formatMeridiem(clock.date)
                    font.pixelSize: Style.heading; font.weight: Font.Medium
                    dim: face.photo ? 1 : Style.textDim; elide: Text.ElideNone
                }
            }
            Label { anchors.horizontalCenter: parent.horizontalCenter; text: Words.locale.toString(clock.date, win.dayFormat); font.pixelSize: Style.title; dim: face.photo ? 1 : Style.textDim; elide: Text.ElideNone }
        }

        MouseArea {
            id: pointer
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.BlankCursor     // it stays where it was, out of sight until it moves
            // The first position is where the pointer already was when the screensaver came; only a move counts.
            property point was: Qt.point(-1, -1)
            onPositionChanged: mouse => {
                if (!win.shown) return;
                if (was.x < 0) { was = Qt.point(mouse.x, mouse.y); return; }
                if (Math.abs(mouse.x - was.x) + Math.abs(mouse.y - was.y) > 4) win.dismissed();
            }
            onPressed: win.dismissed()
            onWheel: win.dismissed()
            Connections { target: win; function onShownChanged() { pointer.was = Qt.point(-1, -1); } }
        }
    }
}
