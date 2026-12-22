// A reading on an empty strip. The 24-hour scale is civil time, even when
// the theme is pinned. Only the time and the playhead change each minute.
import QtQuick
import Quickshell
import "../Look"
import "../Parts"
import "../Look/Dates.js" as Dates

Item {
    id: dial
    required property bool empty
    required property var sky             // the SkyCanvas behind: over a picture it says how deep the shade must be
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
    readonly property string dayFormat: Dates.dayMonth(Words.locale.dateFormat(Locale.LongFormat))
    // Over a picture the words get a soft shade, as deep as the picture there needs and no deeper; over the painted
    // sky, whose colours the theme already keeps readable, only a breath of it, for the sun or a cloud behind them.
    Shade {
        anchors.fill: stack
        depth: dial.sky.targetWallpaper !== "" ? dial.sky.hazeAt(dial.x, dial.y, dial.width, dial.height, Style.textDim) : 0.28
        feather: Style.space(120)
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
                text: Words.locale.toString(clock.date, dial.dayFormat)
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
