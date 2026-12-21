// A year at a glance, and what Calendar adds to one: every day with something on it is washed in the accent,
// stronger the fuller it is, so the busy weeks and the open ones show before a single number is read. Today is
// the one filled disc. A month shows only its own days. Pressing a day opens its month on that day; pressing a
// month's name opens the month. The chosen day's month is always scrolled into view.
// How full each day is comes from the model (CalendarModel.full, from takumi calendar list); the months are laid
// out here from the year's number and the weekday the week starts on.
import QtQuick
import "../Look"
import "../Parts"

Item {
    id: grid
    property string year: ""                 // "2026"
    property string today: ""                // "2026-12-08"
    property string chosen: ""
    property var full: ({})                  // date -> how many things are on it
    property var weekdays: []                // [{ initial, name }], in the week's order
    property int firstDay: 1                 // the weekday a week starts on: 0 Sunday, 1 Monday
    signal picked(string date)
    signal opened(string date)               // a month, by its first day

    readonly property int across: width >= Sizes.yearFour ? 4 : width >= Sizes.yearThree ? 3 : 2
    readonly property int down: Math.ceil(12 / across)
    readonly property real gap: Style.stepRegionWide
    readonly property real monthWidth: Math.floor((width - gap * (across - 1)) / across)
    readonly property real cell: Math.floor(monthWidth / 7)
    // A day's row is as tall as the window allows, between a line that reads and one that does not sprawl
    readonly property real line: Math.max(Sizes.yearLineMin, Math.min(Sizes.yearLineMax,
        Math.floor((height - (down - 1) * Style.stepRegion) / down - Sizes.yearName - Sizes.weekdayRow) / 6))
    readonly property real monthHeight: Sizes.yearName + Sizes.weekdayRow + line * 6
    readonly property real least: Sizes.yearName + Sizes.weekdayRow + Sizes.yearLineMin * 6   // no shorter: one row of months
    // Between the rows of months: the region's gap, closed up as far as a group's when that is all the year needs to fit
    readonly property real fitGap: down < 2 ? 0 : Math.floor((height - down * monthHeight) / (down - 1))
    readonly property real rowGap: fitGap >= Style.stepGroup ? Math.min(Style.stepRegion, fitGap) : Style.stepRegion
    readonly property real pitch: monthHeight + rowGap
    readonly property real tall: down * monthHeight + (down - 1) * rowGap
    // A row of months, scrolled to: its names just clear of the fade above them
    function snap(row) { return row <= 0 ? 0 : row * pitch - Style.fadeEdge; }
    // The chosen day's month, whole: where it starts and ends in the year
    function span() {
        if (year === "" || chosen.slice(0, 4) !== year) return null;
        const m = Number(chosen.slice(5, 7)) - 1, row = Math.floor(m / across);
        const lead = (new Date(Number(year), m, 1).getDay() - firstDay + 7) % 7, count = new Date(Number(year), m + 1, 0).getDate();
        const top = row * pitch;
        return { row: row, top: top, bottom: top + Sizes.yearName + Sizes.weekdayRow + Math.ceil((lead + count) / 7) * line };
    }
    // Where the year rests: the first row start that shows the chosen month whole. It may scroll that far even past
    // its end, so that the names at the top are never under the fade when it comes to rest.
    readonly property real rest: {
        const s = span();
        if (!s) return 0;
        let k = 0;
        while (k < s.row && snap(k) + height < s.bottom) k++;
        return snap(k);
    }
    readonly property real room: Math.max(0, tall - height, rest)
    property real offset: 0
    // The chosen day's month is in view, whole and clear of the fade: the year opens at its rest, and a new year or
    // a new day brings it back. A month already in view stays where it is.
    function reveal() {
        offset = Math.min(offset, room);
        const s = span();
        if (!s || (s.top >= offset + (offset > 0 ? Style.fadeEdge : 0) && s.bottom <= offset + height)) return;
        offset = rest;
    }
    onYearChanged: Qt.callLater(reveal)
    onChosenChanged: Qt.callLater(reveal)
    onRoomChanged: Qt.callLater(reveal)
    onAcrossChanged: Qt.callLater(reveal)
    Component.onCompleted: reveal()
    clip: true

    function two(n) { return (n < 10 ? "0" : "") + n; }
    // The days of month m (0 to 11), in six weeks of seven: a number, or 0 where the month has no day.
    function weeks(m) {
        const y = Number(year), lead = (new Date(y, m, 1).getDay() - firstDay + 7) % 7, count = new Date(y, m + 1, 0).getDate(), out = [];
        for (let i = 0; i < 42; i++) out.push(i >= lead && i < lead + count ? i - lead + 1 : 0);
        return out;
    }

    Item {
        y: -grid.offset
        width: grid.width
        height: grid.tall

        Repeater {
            model: grid.year !== "" ? 12 : 0
            delegate: Item {
                id: month
                required property int index
                readonly property string key: grid.year + "-" + grid.two(index + 1)
                readonly property bool current: grid.today.slice(0, 7) === key
                x: (index % grid.across) * (grid.monthWidth + grid.gap)
                y: Math.floor(index / grid.across) * grid.pitch
                width: grid.monthWidth
                height: grid.monthHeight

                Pressable {
                    x: -Style.stepItem
                    width: monthName.implicitWidth + Style.stepItem * 2
                    height: Sizes.yearName
                    color: pressed ? Theme.tint(Style.fillPressed) : hovered ? Theme.tint(Style.fillHover) : "transparent"
                    accessibleName: monthName.text
                    onClicked: grid.opened(month.key + "-01")
                    Text {
                        id: monthName
                        x: Style.stepItem
                        anchors.verticalCenter: parent.verticalCenter
                        text: Words.locale.standaloneMonthName(month.index, Locale.LongFormat)
                        color: month.current ? Theme.accent : Theme.foreground
                        font.family: Style.uiFamily
                        font.pixelSize: Style.title
                        font.weight: Font.Medium
                    }
                }
                Repeater {
                    model: grid.weekdays
                    delegate: Text {
                        required property var modelData
                        required property int index
                        x: index * grid.cell
                        y: Sizes.yearName
                        width: grid.cell
                        height: Sizes.weekdayRow
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        text: modelData.initial
                        color: Theme.withAlpha(Theme.foreground, Style.textFaint)
                        font.family: Style.uiFamily
                        font.pixelSize: Style.micro
                    }
                }
                Repeater {
                    model: grid.weeks(month.index)
                    delegate: Item {
                        id: day
                        required property int modelData
                        required property int index
                        readonly property string date: month.key + "-" + grid.two(modelData)
                        readonly property int things: modelData > 0 ? (grid.full[date] ?? 0) : 0
                        readonly property bool isToday: modelData > 0 && date === grid.today
                        visible: modelData > 0
                        x: (index % 7) * grid.cell
                        y: Sizes.yearName + Sizes.weekdayRow + Math.floor(index / 7) * grid.line
                        width: grid.cell
                        height: grid.line

                        Rectangle {
                            anchors.centerIn: parent
                            width: Math.min(parent.width, parent.height) - Style.stepHair; height: width; radius: width / 2
                            color: day.isToday ? Theme.accent
                                 : dayArea.containsMouse ? Theme.tint(0.12)
                                 : day.things > 0 ? Theme.accentTint(day.things >= 4 ? 0.34 : day.things === 3 ? 0.26 : day.things === 2 ? 0.18 : 0.11)
                                 : "transparent"
                            border.width: !day.isToday && grid.chosen === day.date ? Style.hairline : 0
                            border.color: Theme.withAlpha(Theme.foreground, Style.textFaint)
                            scale: dayArea.pressed ? Style.press : 1
                        }
                        Text {
                            anchors.centerIn: parent
                            text: day.modelData
                            color: day.isToday ? Theme.accentInk : Theme.withAlpha(Theme.foreground, day.things > 0 ? 1 : Style.textDim)
                            font.family: Style.uiFamily
                            font.pixelSize: Style.micro
                            font.weight: day.isToday || day.things > 0 ? Font.Medium : Font.Normal
                            font.features: { "tnum": 1 }
                        }
                        MouseArea {
                            id: dayArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            Accessible.role: Accessible.Button
                            Accessible.name: day.date + (day.things > 0 ? ": " + day.things : "")
                            onClicked: grid.picked(day.date)
                        }
                    }
                }
            }
        }
    }
    // A soft fade where the months run under the line above them
    Rectangle {
        width: parent.width
        height: Style.fadeEdge
        visible: grid.offset > 0
        gradient: Gradient {
            GradientStop { position: 0.0; color: Theme.background }
            GradientStop { position: 1.0; color: Theme.withAlpha(Theme.background, 0) }
        }
    }
    WheelHandler {
        enabled: grid.room > 0
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: event => {
            const d = event.pixelDelta.y !== 0 ? event.pixelDelta.y : event.angleDelta.y / 2;
            grid.offset = Math.max(0, Math.min(grid.room, grid.offset - d));
        }
    }
}
