// The screensaver: a minute before the screen locks, the sky comes over every window with the time and the date
// in it, the way the Lock draws them, without a field (takumi power idle asks for it; takumi switch screensaver
// turns it off, or shows it now). Any key, press or movement of the pointer takes it away, and it never locks:
// the Lock does that a minute later. It comes in slowly, by opacity alone, so Reduce Motion keeps it; it goes
// quickly. The clock moves a few pixels each minute so nothing stays lit in one place. See docs/power.md.
import QtQuick
import Quickshell
import Quickshell.Wayland
import "../Look"
import "../Parts"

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

    Item {
        id: veil
        anchors.fill: parent
        opacity: win.shown ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: win.shown ? 1200 : 180; easing.type: win.shown ? Easing.InOutQuad : Easing.OutQuad } }
        focus: win.shown
        Keys.onPressed: event => { event.accepted = true; win.dismissed(); }

        SkyCanvas { id: sky; anchors.fill: parent; poll: win.poll }

        Column {
            id: face
            // In the sky above the ridges when the painting says where they are; centred over a picture.
            readonly property real room: sky.ridgeTop > 0 ? sky.ridgeTop : win.height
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
                    font.letterSpacing: size * Style.displayTracking
                    elide: Text.ElideNone
                }
                Label {
                    visible: Style.formatMeridiem(clock.date) !== ""
                    anchors { left: time.right; leftMargin: Style.space(8); baseline: time.baseline }
                    text: Style.formatMeridiem(clock.date)
                    font.pixelSize: Style.heading; font.weight: Font.Medium
                    dim: Style.textDim; elide: Text.ElideNone
                }
            }
            Label { anchors.horizontalCenter: parent.horizontalCenter; text: Qt.formatDateTime(clock.date, "dddd d MMMM"); font.pixelSize: Style.title; dim: Style.textDim; elide: Text.ElideNone }
        }

        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            // The first position is where the pointer already was when the screensaver came; only a move counts.
            property point was: Qt.point(-1, -1)
            onPositionChanged: mouse => {
                if (!win.shown) return;
                if (was.x < 0) { was = Qt.point(mouse.x, mouse.y); return; }
                if (Math.abs(mouse.x - was.x) + Math.abs(mouse.y - was.y) > 4) win.dismissed();
            }
            onPressed: win.dismissed()
            onWheel: win.dismissed()
            Connections { target: win; function onShownChanged() { parent.was = Qt.point(-1, -1); } }
        }
    }
}
