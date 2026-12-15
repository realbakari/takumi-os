// A reading on an empty strip. The 24-hour scale is civil time, even when
// the theme is pinned. Only the time and the playhead change each minute.
import QtQuick
import Quickshell
import "../Look"
import "../Parts"
import "Dates.js" as Dates

Item {
    id: dial
    required property bool empty
    property bool photo: false            // the sky is a picture, not the painting (Sky.qml)
    signal openToday()
    width: Style.skyDial
    height: stack.implicitHeight
    enabled: empty
    visible: opacity > 0
    opacity: empty ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: Style.calmFade } }
    transform: Translate {
        y: dial.empty || Style.reduceMotion ? 0 : -Style.stepGroup
        Behavior on y { NumberAnimation { duration: Style.fold; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.easeOut } }
    }
    SystemClock { id: clock; precision: SystemClock.Minutes }
    // The weekday, day and month as the person's language writes them (Dates.js).
    readonly property string dayFormat: Dates.dayMonth((Words.language ? Qt.locale(Words.language) : Qt.locale()).dateFormat(Locale.LongFormat))
    // Local contrast leaves most of a photograph untouched, including the horizon. Over the painted sky, whose
    // colours the theme already keeps readable, the wash is only a breath: strong enough there, it reads as a smudge.
    Canvas {
        anchors.centerIn: parent
        width: dial.width * 2.8
        height: dial.height * 3.4
        readonly property color ink: Theme.background
        readonly property real depth: dial.photo ? 0.82 : 0.32
        onInkChanged: requestPaint()
        onDepthChanged: requestPaint()
        onVisibleChanged: if (visible) requestPaint()
        onPaint: {
            const c = getContext("2d");
            c.reset();
            c.scale(width, height);
            // Eased to nothing, so no edge is ever seen.
            const g = c.createRadialGradient(0.5, 0.5, 0, 0.5, 0.5, 0.5);
            g.addColorStop(0, Theme.withAlpha(ink, depth));
            g.addColorStop(0.45, Theme.withAlpha(ink, depth * 0.7));
            g.addColorStop(0.75, Theme.withAlpha(ink, depth * 0.22));
            g.addColorStop(1, Theme.withAlpha(ink, 0));
            c.fillStyle = g;
            c.fillRect(0, 0, 1, 1);
        }
    }

    Column {
        id: stack
        width: parent.width
        Row {
            spacing: Style.stepItem
            Icon {
                anchors.verticalCenter: parent.verticalCenter
                name: Theme.phase === "night" ? "moon" : "sun"
                color: Theme.foreground
                size: Style.icon
            }
            Label {
                width: dial.width - Style.icon - Style.stepItem
                text: Qt.formatDateTime(clock.date, dial.dayFormat)
                font.pixelSize: Style.title
                font.weight: Font.DemiBold
            }
        }
        Row {
            spacing: Style.stepItem
            Label {
                id: hour
                text: Style.formatLockTime(clock.date)
                readonly property int clockSize: Math.min(Style.skyClock, (dial.width - suffix.width - Style.stepItem) / 2.55)
                font.pixelSize: clockSize
                tracked: false; font.letterSpacing: clockSize * Style.displayTracking
                font.weight: Font.Light
            }
            Label {
                id: suffix
                anchors.baseline: hour.baseline
                text: Style.formatMeridiem(clock.date)
                micro: true
                dim: Style.textDim
                font.pixelSize: Style.subtitle
            }
        }
        DayRail {
            id: rail
            width: dial.width
            onChosen: stamp => Quickshell.execDetached(["takumi", "earlier", "open", "today " + stamp])
            Label {
                anchors.top: parent.bottom
                text: Words.tr("Earlier") + " · " + rail.reading
                visible: rail.preview
                font.weight: Font.DemiBold
            }
        }
    }
    Accessible.role: Accessible.Button
    Accessible.name: Words.tr("Today") + " · " + Style.formatTime(clock.date)
    Accessible.onPressAction: openToday()
    MouseArea {
        width: parent.width; height: rail.y
        cursorShape: Qt.PointingHandCursor
        onClicked: dial.openToday()
    }
}
