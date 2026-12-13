// The day as a scale, midnight to midnight: a quiet tick each hour and a longer one with its time every three, how
// much happened in each quarter of an hour as grey bars, a fainter band where the computer was in use, and the
// line, in the accent, where you are in the day. Press or drag anywhere on it and the line follows the pointer while
// the nearest moment is chosen; letting go settles the line on that moment. The wheel steps moment by moment. The
// line jumps and never glides: scrubbing is done often, and the pointer is already where it goes. Today's hours to
// come stay fainter, with nothing in them.
import QtQuick
import "../Look"
import "../Parts"

Item {
    id: dayScale
    property var earlier: null                         // EarlierModel
    readonly property real start: earlier?.info?.start ?? 0
    readonly property real end: earlier?.info?.end ?? 1
    readonly property real until: earlier?.info?.today ? (earlier?.info?.now ?? end) : end
    readonly property real span: Math.max(1, end - start)
    // Local sizes, from the shell's scale: the time over the line, the bars, the band, the hours.
    readonly property int timeRoom: Style.space(22)
    readonly property int barsHeight: Style.space(34)
    readonly property int bandHeight: Style.space(3)
    readonly property int hoursRoom: Style.space(20)
    readonly property int bins: 96                     // a quarter of an hour each
    implicitHeight: timeRoom + barsHeight + Style.space(4) + bandHeight + Style.space(6) + hoursRoom

    function xOf(t) { return Math.max(0, Math.min(1, (t - start) / span)) * width; }
    function tOf(x) { return Math.max(start, Math.min(until - 1, start + Math.max(0, Math.min(1, x / Math.max(1, width))) * span)); }

    readonly property var counts: {
        const c = new Array(bins).fill(0);
        for (const m of (earlier ? earlier.shown : [])) {
            const i = Math.floor((m.t - start) / span * bins);
            if (i >= 0 && i < bins) c[i]++;
        }
        return c;
    }
    readonly property int most: Math.max(1, ...counts)

    Accessible.role: Accessible.Slider
    Accessible.name: Words.tr("Where you are in the day")
    Accessible.description: earlier && earlier.playhead > 0 ? Style.formatTime(new Date(earlier.playhead * 1000)) : ""

    // How much happened, a quarter of an hour at a time.
    Item {
        id: bars
        y: dayScale.timeRoom
        width: parent.width; height: dayScale.barsHeight
        Repeater {
            model: dayScale.bins
            delegate: Rectangle {
                required property int index
                readonly property int n: dayScale.counts[index] ?? 0
                visible: n > 0
                x: index * bars.width / dayScale.bins + Style.space(1)
                width: Math.max(1, bars.width / dayScale.bins - Style.space(2))
                height: Math.max(Style.space(3), bars.height * Math.sqrt(n / dayScale.most))
                anchors.bottom: parent.bottom
                radius: Math.min(width / 2, Style.space(2))
                color: Theme.tint(Style.textFaint * 0.6)
            }
        }
    }
    // The line the day sits on: whole for the hours gone, faint for those to come.
    Rectangle {
        id: base
        y: bars.y + bars.height
        width: dayScale.xOf(dayScale.until); height: Style.hairline
        color: Theme.tint(Style.lineHair * 2)
    }
    Rectangle {
        y: base.y; x: base.width
        width: parent.width - base.width; height: Style.hairline
        color: Theme.tint(Style.lineHair)
    }
    // When the computer was in use: the apps' spans.
    Item {
        id: band
        y: base.y + Style.space(4)
        width: parent.width; height: dayScale.bandHeight
        Repeater {
            model: dayScale.earlier ? dayScale.earlier.spans : []
            delegate: Rectangle {
                required property var modelData
                x: dayScale.xOf(modelData.t)
                width: Math.max(Style.space(2), dayScale.xOf(modelData.end) - x)
                height: band.height; radius: height / 2
                color: Theme.tint(Style.fillTile * 2)
            }
        }
    }
    // Every hour gets a tick. Reduce the number of labels when the first
    // left-aligned time and its centred neighbour would run together.
    readonly property int hourStep: width < Style.space(Style.twelveHour ? 300 : 144) ? 12
        : width < Style.space(Style.twelveHour ? 560 : 260) ? 6 : 3
    Repeater {
        model: 25
        delegate: Item {
            required property int index
            readonly property bool major: index % dayScale.hourStep === 0
            x: index * dayScale.width / 24
            y: band.y + band.height + Style.space(2)
            Rectangle {
                x: index === 24 ? -width : (index === 0 ? 0 : -width / 2)
                width: Style.hairline; height: parent.major ? Style.space(6) : Style.space(3)
                color: Theme.tint(parent.major ? Style.lineHair * 3 : Style.lineHair * 2)
            }
            Label {
                visible: parent.major && index < 24
                y: Style.space(6)
                x: index === 0 ? 0 : -implicitWidth / 2
                text: {
                    if (!Style.twelveHour) return (index < 10 ? "0" : "") + index;
                    const h = index % 12 === 0 ? 12 : index % 12;
                    return h + (index < 12 ? " AM" : " PM");
                }
                font.pixelSize: Style.caption
                dim: Style.textMicro
            }
        }
    }
    // Where you are: the one accent on the scale, and its time over it.
    Rectangle {
        id: line
        visible: !!dayScale.earlier && dayScale.earlier.playhead >= dayScale.start && dayScale.earlier.playhead < dayScale.end
        x: Math.round(dayScale.xOf(dayScale.earlier ? dayScale.earlier.playhead : 0) - width / 2)
        y: dayScale.timeRoom - Style.space(2)
        width: Style.space(2); height: dayScale.barsHeight + Style.space(2) + Style.space(4) + dayScale.bandHeight
        radius: width / 2
        color: Theme.accent
    }
    Label {
        visible: line.visible
        y: 0
        x: Math.max(0, Math.min(dayScale.width - implicitWidth, line.x + line.width / 2 - implicitWidth / 2))
        text: dayScale.earlier ? Style.formatTime(new Date(dayScale.earlier.playhead * 1000)) : ""
        font.pixelSize: Style.caption
        font.weight: Font.DemiBold
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        preventStealing: true
        onPressed: mouse => dayScale.earlier.scrub(dayScale.tOf(mouse.x))
        onPositionChanged: mouse => { if (pressed) dayScale.earlier.scrub(dayScale.tOf(mouse.x)); }
        onReleased: dayScale.earlier.settle()
        onWheel: wheel => {
            const d = wheel.angleDelta.y !== 0 ? wheel.angleDelta.y : -wheel.angleDelta.x;
            if (d !== 0) dayScale.earlier.step(d > 0 ? -1 : 1);
        }
    }
}
