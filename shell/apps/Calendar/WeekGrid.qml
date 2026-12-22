// A week by the hour: seven days side by side, what lasts all day in a strip under their names, and under
// that the hours, each thing where it starts and as tall as it lasts, in its calendar's colour as a faint wash
// with a rail. Things at one time share the day's width, three at most: past that the third column counts the
// rest ("+2"), and pressing it chooses the day, whose pane lists them all. A thing too narrow for a word keeps
// its rail and its wash, and its title is in the day's pane; a long one keeps its name in sight while its start is
// scrolled away. In a narrow window each day is named by its initial over its number. What is over is dimmed, so what
// is still to come is what you see; a line in the accent crosses today at this minute. The week opens on a whole
// hour, an hour before its first thing, or before now when that is earlier, and never with now out of sight; the
// wheel, a touchpad or a finger moves through the day.
// Pressing a day chooses it; pressing an hour twice starts an event at that hour.
// The week is one of the month's own rows (takumi calendar list): only where a thing sits is worked out here.
import QtQuick
import "../Look"
import "../Parts"

Item {
    id: grid
    property var week: null                  // { days: [seven days, each with its items] }
    property var weekdays: []                // [{ initial, name }], in the week's order
    property string chosen: ""
    property bool twelve: false              // the clock's format
    signal picked(string date)
    signal wanted(string date, string from)  // an event at this hour of this day

    readonly property var days: week ? week.days : []
    readonly property string key: days.length > 0 ? days[0].date : ""
    readonly property real gutter: Sizes.hourGutter
    readonly property real dayWidth: (width - gutter) / 7
    readonly property real edge: Style.stepHair + Style.hairline     // from a day's edge to the things in it
    readonly property bool initials: dayWidth < Style.space(70)      // a day's name as its initial, over its number
    readonly property int lanesMost: 3                                // things side by side; past that a "+n" column
    readonly property real wordsAbove: Style.space(40)               // a thing this wide has room for its title
    readonly property int stripLines: Math.min(3, days.reduce((most, d) => Math.max(most, d.items.filter(i => grid.whole(i)).length), 0))
    readonly property real stripHeight: stripLines > 0 ? stripLines * Sizes.itemLine + Style.stepItem : 0
    readonly property real hoursTop: Sizes.weekHead + stripHeight
    readonly property real room: Math.max(0, Sizes.hour * 24 - (height - hoursTop))
    readonly property real least: hoursTop + Sizes.hour * 3          // no shorter: three hours show under the days
    property real offset: 0
    property bool moved: false               // by hand, so a new size of the window leaves it where it is
    function hours(by) { moved = true; offset = Math.max(0, Math.min(room, offset + by * Sizes.hour)); }
    property int minute: 0                   // minutes into today, by this computer's clock
    property string today: ""

    // A thing's title in lines <width> wide, <most> at most: whole words to a line; a word wider than the line has
    // a line to itself, cut short; the last line takes the rest, cut short.
    FontMetrics { id: titleMetrics; font.family: Style.uiFamily; font.pixelSize: Style.micro; font.weight: Font.Medium }
    readonly property real titleLine: Math.round(titleMetrics.height * 0.95)
    function titleLines(title, width, most) {
        const words = String(title).split(/\s+/).filter(w => w !== ""), out = [];
        let i = 0;
        while (i < words.length) {
            if (out.length === most - 1) { out.push(words.slice(i).join(" ")); break; }
            let line = words[i++];
            while (i < words.length && titleMetrics.advanceWidth(line + " " + words[i]) <= width) line += " " + words[i++];
            out.push(line);
        }
        return out;
    }
    function whole(item) { return item.allday === true || String(item.start).indexOf("T") < 0; }
    function minutes(stamp, date) {          // minutes into <date> of "YYYY-MM-DDTHH:MM", held inside that day
        const s = String(stamp);
        if (s.slice(0, 10) < date) return 0;
        if (s.slice(0, 10) > date) return 1440;
        return Number(s.slice(11, 13)) * 60 + Number(s.slice(14, 16));
    }
    function hourWord(h) { return twelve ? ((h % 12) || 12) + (h < 12 ? " AM" : " PM") : (h < 10 ? "0" : "") + h + ":00"; }
    function nowWord() {
        const h = Math.floor(minute / 60), m = minute % 60, mm = (m < 10 ? "0" : "") + m;
        return twelve ? ((h % 12) || 12) + ":" + mm : (h < 10 ? "0" : "") + h + ":" + mm;
    }
    // The things of a day with an hour, each with where it sits: from, to (minutes), lane and lanes (side by side).
    // Where more than lanesMost overlap, the last column is one entry for all the things that would be in it or
    // after it: { more: how many, items, from, to, lane, lanes }.
    // In a day too narrow for lanes with words (slim), they cascade instead: each lies over the one before it, a
    // little to the right (depth), so every one shows the start of its title; those that start together share (peers).
    function laid(day) {
        const timed = day.items.filter(i => !grid.whole(i)).map(i => {
            const from = grid.minutes(i.start, day.date);
            return { item: i, from: from, to: Math.max(from + 30, grid.minutes(i.end || i.start, day.date)), lane: 0, lanes: 1 };
        }).sort((a, b) => a.from - b.from || b.to - a.to);
        let group = [], ends = [], until = -1;
        const rest = [];
        const close = () => {
            if (ends.length > lanesMost) {
                const over = group.filter(g => g.lane >= lanesMost - 1);
                for (const g of group) { g.lanes = lanesMost; g.hidden = g.lane >= lanesMost - 1; }
                rest.push({ more: over.length, items: over.map(g => g.item), lane: lanesMost - 1, lanes: lanesMost,
                            from: Math.min.apply(null, over.map(g => g.from)), to: Math.max.apply(null, over.map(g => g.to)) });
            } else for (const g of group) g.lanes = ends.length;
            if (ends.length > 1 && (grid.dayWidth - grid.edge * 2) / Math.min(ends.length, lanesMost) < Style.space(56)) {
                const seen = group.filter(g => !g.hidden), over = ends.length > lanesMost;
                for (const g of seen) {
                    const peers = seen.filter(o => Math.abs(o.from - g.from) < 30);
                    g.slim = true; g.over = over; g.peers = peers.length; g.peer = peers.indexOf(g);
                    // How long until something lies over it: its words keep to that part
                    g.clear = Math.min(g.to, ...seen.filter(o => o.from >= g.from + 30 && o.from < g.to).map(o => o.from)) - g.from;
                    g.depth = seen.filter(o => o.from <= g.from - 30 && o.to > g.from).length;
                }
                if (over) Object.assign(rest[rest.length - 1], { slim: true, over: true });
            }
            group = []; ends = [];
        };
        for (const t of timed) {
            if (t.from >= until) close();
            let lane = ends.findIndex(e => e <= t.from);
            if (lane < 0) { lane = ends.length; ends.push(t.to); } else ends[lane] = t.to;
            t.lane = lane; group.push(t); until = Math.max(until, t.to);
        }
        close();
        return timed.filter(t => !t.hidden).concat(rest);
    }
    function tick() {
        const d = new Date(), two = n => (n < 10 ? "0" : "") + n;
        minute = d.getHours() * 60 + d.getMinutes();
        today = d.getFullYear() + "-" + two(d.getMonth() + 1) + "-" + two(d.getDate());
    }
    // Where the week opens: an hour before its first thing, or before now if today is in it and that is earlier;
    // and where now would be below what shows, far enough down that it stands two thirds of the way.
    function rest() {
        let first = 9 * 60;
        const starts = [];
        for (const d of days) for (const i of d.items) if (!whole(i)) starts.push(minutes(i.start, d.date));
        if (starts.length > 0) first = Math.min.apply(null, starts);
        const here = days.some(d => d.date === today);
        if (here) first = Math.min(first, minute);
        // Always on a whole hour, so the first hour's name is never cut
        const lead = Math.floor(first / 60) - 1, now = Math.round(minute / 60 - (height - hoursTop) * 2 / 3 / Sizes.hour);
        offset = Math.max(0, Math.min(room, (here ? Math.max(lead, now) : lead) * Sizes.hour - Style.stepGroup));
        moved = false;
    }
    onKeyChanged: rest()
    onRoomChanged: if (moved) offset = Math.min(offset, room); else rest()
    Component.onCompleted: { tick(); rest(); }
    Timer { interval: 20000; running: grid.visible; repeat: true; triggeredOnStart: true; onTriggered: grid.tick() }

    // ---- The days' names, the chosen one washed down the whole week
    Repeater {
        model: grid.days
        delegate: Item {
            id: head
            required property var modelData
            required property int index
            readonly property bool current: grid.chosen === modelData.date
            x: grid.gutter + Math.round(index * grid.dayWidth)
            width: Math.round(grid.dayWidth)
            height: grid.height

            Rectangle {
                anchors.fill: parent
                anchors.leftMargin: Style.stepHair; anchors.rightMargin: Style.stepHair
                radius: Style.slotRadius
                color: Theme.tint(head.current ? 0.045 : 0)
            }
            Rectangle { visible: head.index > 0; y: Sizes.weekHead; width: Style.hairline; height: parent.height - y; color: Theme.tint(0.06) }
            Pressable {   // keys: the arrows
                width: parent.width
                height: Sizes.weekHead
                color: "transparent"
                accessibleName: head.modelData.long
                onClicked: grid.picked(head.modelData.date)
                // Wide: "Tue 15" on one line. Narrow: "T" over "15".
                Grid {
                    anchors.centerIn: parent
                    columns: grid.initials ? 1 : 2
                    columnSpacing: Style.stepSnug
                    rowSpacing: Style.stepHair
                    horizontalItemAlignment: Grid.AlignHCenter
                    verticalItemAlignment: Grid.AlignVCenter
                    Text {
                        text: grid.weekdays.length !== 7 ? "" : grid.initials ? grid.weekdays[head.index].initial : grid.weekdays[head.index].short
                        color: Theme.withAlpha(Theme.foreground, head.modelData.today || head.current ? 1 : Style.textMicro)
                        font.family: Style.uiFamily
                        font.pixelSize: grid.initials ? Style.micro : Style.body
                    }
                    Rectangle {
                        width: Math.max(Sizes.todayDisc, dayNumber.implicitWidth + Style.stepItem); height: Sizes.todayDisc; radius: height / 2
                        color: head.modelData.today ? Theme.accent : "transparent"
                        Text {
                            id: dayNumber
                            anchors.centerIn: parent
                            text: head.modelData.number
                            color: head.modelData.today ? Theme.accentInk : Theme.withAlpha(Theme.foreground, head.current ? 1 : Style.textDim)
                            font.family: Style.uiFamily
                            font.pixelSize: Style.subtitle
                            font.weight: head.modelData.today || head.current ? Font.DemiBold : Font.Normal
                            font.features: { "tnum": 1 }
                        }
                    }
                }
            }
            // What lasts the whole day
            Column {
                x: Style.stepTight
                y: Sizes.weekHead
                width: parent.width - Style.stepTight * 2
                Repeater {
                    model: head.modelData.items.filter(i => grid.whole(i)).slice(0, grid.stripLines)
                    delegate: Item {
                        id: allDay
                        required property var modelData
                        width: parent.width
                        height: Sizes.itemLine
                        Rectangle {
                            anchors.fill: parent; anchors.topMargin: Style.hairline; anchors.bottomMargin: Style.hairline
                            radius: Style.stepTight
                            color: Theme.withAlpha(Sizes.tone(allDay.modelData.colour), 0.14)
                        }
                        Text {
                            anchors.fill: parent; anchors.leftMargin: Style.stepSnug; anchors.rightMargin: Style.stepTight
                            verticalAlignment: Text.AlignVCenter
                            // Too narrow for "Geburtstag von Ana Silva": whose it is, not that it is one
                            text: allDay.modelData.who && titleMetrics.advanceWidth(allDay.modelData.title) > width ? allDay.modelData.who : allDay.modelData.title
                            horizontalAlignment: Text.AlignLeft
                            color: Theme.foreground
                            elide: Text.ElideRight
                            textFormat: Text.PlainText
                            font.family: Style.uiFamily
                            font.pixelSize: Style.micro
                        }
                    }
                }
            }
        }
    }
    Rectangle { y: grid.hoursTop; width: parent.width; height: Style.hairline; color: Theme.tint(0.10) }

    // ---- The hours
    Item {
        id: hours
        y: grid.hoursTop + Style.hairline
        width: parent.width
        height: parent.height - y
        clip: true

        Item {
            id: sheet
            y: -grid.offset
            width: parent.width
            height: Sizes.hour * 24

            Repeater {
                model: 24
                delegate: Item {
                    id: line
                    required property int index
                    y: index * Sizes.hour
                    width: sheet.width
                    Rectangle { visible: line.index > 0; x: grid.gutter; width: parent.width - x; height: Style.hairline; color: Theme.tint(0.06) }
                    Text {
                        // The hour steps aside for the minute when now is beside it
                        visible: line.index > 0 && !(nowLine.visible && Math.abs(grid.minute - line.index * 60) < 20)
                        anchors.right: parent.left; anchors.rightMargin: -(grid.gutter - Style.stepItem)
                        y: -implicitHeight / 2
                        text: grid.hourWord(line.index)
                        color: Theme.withAlpha(Theme.foreground, Style.textFaint)
                        font.family: Style.uiFamily
                        font.pixelSize: Style.micro
                        font.features: { "tnum": 1 }
                    }
                }
            }

            Repeater {
                model: grid.days
                delegate: Item {
                    id: column
                    required property var modelData
                    required property int index
                    readonly property bool over: modelData.date < grid.today
                    x: grid.gutter + Math.round(index * grid.dayWidth)
                    width: Math.round(grid.dayWidth)
                    height: sheet.height

                    readonly property var placed: grid.laid(modelData)

                    MouseArea {
                        anchors.fill: parent
                        onClicked: grid.picked(column.modelData.date)
                        onDoubleClicked: mouse => {
                            const h = Math.max(0, Math.min(23, Math.floor(mouse.y / Sizes.hour)));
                            grid.wanted(column.modelData.date, (h < 10 ? "0" : "") + h + ":00");
                        }
                    }
                    Repeater {
                        model: column.placed
                        delegate: Pressable {   // keys: the arrows
                            id: block
                            required property var modelData
                            readonly property bool rest: modelData.more !== undefined
                            readonly property color tone: rest ? Theme.withAlpha(Theme.foreground, Style.textDim) : Sizes.tone(modelData.item.colour)
                            readonly property bool past: column.over || (column.modelData.date === grid.today && modelData.to <= grid.minute)
                            readonly property real lane: (column.width - grid.edge * 2) / modelData.lanes
                            readonly property bool worded: width >= grid.wordsAbove
                            readonly property bool slim: modelData.slim === true
                            readonly property real whole: column.width - grid.edge * 2
                            readonly property real tail: Style.space(22)          // the "+n" beside a cascade
                            readonly property real inset: slim && !rest ? modelData.depth * Style.stepItem : 0
                            readonly property real share: slim && !rest ? (whole - inset - (modelData.over ? tail : 0)) / modelData.peers : 0
                            // A long thing keeps its name in sight while its start is scrolled away, unless what lies over it
                            // there leaves no room: the first minute of it in sight, and how long is free from there
                            readonly property int sight: Math.max(modelData.from, Math.ceil(grid.offset / Sizes.hour * 60))
                            readonly property int free: rest || sight >= modelData.to ? 0 : Math.min(modelData.to, ...(slim ? column.placed : [])
                                .filter(o => o.depth > modelData.depth && o.to > sight).map(o => Math.max(sight, o.from))) - sight
                            readonly property bool holds: sight > modelData.from && free >= 30
                            // As tall as its words may be
                            readonly property real open: rest ? height : holds ? free / 60 * Sizes.hour
                                : slim ? Math.min(height, Math.round(modelData.clear / 60 * Sizes.hour)) : height
                            z: slim && !rest ? modelData.depth : 0
                            x: grid.edge + (!slim ? Math.round(modelData.lane * lane) : rest ? Math.round(whole - tail) : Math.round(inset + modelData.peer * share))
                            y: Math.round(modelData.from / 60 * Sizes.hour) + Style.hairline
                            width: Math.round(!slim ? lane : rest ? tail : share) - Style.stepHair
                            height: Math.max(Sizes.itemLine, Math.round((modelData.to - modelData.from) / 60 * Sizes.hour) - Style.stepHair)
                            radius: Style.stepSnug
                            opacity: past ? Style.textFaint : 1
                            color: rest ? Theme.tint(pressed ? Style.fillPressed : hovered ? Style.fillSelected : Style.fillHover)
                                        // Solid over the page, so in a cascade nothing under it shows through its words
                                        : Qt.tint(Theme.background, Theme.withAlpha(tone, pressed ? 0.26 : hovered ? 0.22 : 0.16))
                            border.width: slim && !rest && modelData.depth > 0 ? Style.hairline : 0
                            border.color: Theme.background
                            accessibleName: rest ? Words.n(modelData.more, "{n} more", "{n} more") + ": " + modelData.items.map(i => i.title).join(", ")
                                                 : modelData.item.title + ", " + modelData.item.time
                            onClicked: grid.picked(column.modelData.date)
                            clip: true

                            Rectangle {
                                visible: !block.rest
                                x: Style.stepHair; y: Style.stepHair; width: Sizes.rail; height: parent.height - Style.stepHair * 2; radius: width / 2
                                color: block.tone
                            }
                            // The rest at this time: how many, where they fit
                            Text {
                                visible: block.rest && implicitWidth <= block.width - Style.stepTight
                                anchors.horizontalCenter: parent.horizontalCenter
                                y: Style.stepHair
                                text: block.rest ? "+" + block.modelData.more : ""
                                color: Theme.withAlpha(Theme.foreground, Style.textDim)
                                font.family: Style.uiFamily
                                font.pixelSize: Style.micro
                                font.weight: Font.Medium
                                font.features: { "tnum": 1 }
                            }
                            Column {
                                visible: !block.rest && block.worded
                                x: Style.stepHair + Sizes.rail + Style.stepTight
                                y: Math.max(Style.stepHair, block.holds ? Math.min(grid.offset - block.y + Style.stepHair, block.height - implicitHeight - Style.stepHair) : 0)
                                width: parent.width - x
                                // The title in as many lines as the block is tall for, cut short only where it must
                                Column {
                                    id: blockTitle
                                    width: parent.width
                                    Repeater {
                                        model: block.rest ? [] : grid.titleLines(block.modelData.item.title, blockTitle.width,
                                            Math.max(1, Math.floor((block.open - Style.stepHair * 2) / grid.titleLine)))
                                        delegate: Text {
                                            required property string modelData
                                            width: blockTitle.width
                                            height: grid.titleLine
                                            text: modelData
                                            color: Theme.foreground
                                            elide: Text.ElideRight
                                            horizontalAlignment: Text.AlignLeft
                                            textFormat: Text.PlainText
                                            font: titleMetrics.font
                                        }
                                    }
                                }
                                Text {
                                    // Under the title when there is room, and only whole
                                    visible: block.open >= blockTitle.height + Sizes.itemLine && implicitWidth <= width
                                    width: parent.width
                                    // The whole stretch where it fits, else when it starts
                                    text: block.rest ? "" : block.width >= Sizes.timeAbove ? block.modelData.item.time : String(block.modelData.item.time).split(" ")[0]
                                    color: Theme.withAlpha(Theme.foreground, Style.textDim)
                                    elide: Text.ElideRight
                                    font.family: Style.uiFamily
                                    font.pixelSize: Style.micro
                                    font.features: { "tnum": 1 }
                                }
                            }
                        }
                    }
                }
            }

            // Now: the minute in the margin, and a line across today
            Item {
                id: nowLine
                readonly property int at: grid.days.findIndex(d => d.date === grid.today)
                visible: at >= 0
                y: Math.round(grid.minute / 60 * Sizes.hour)
                width: sheet.width
                Text {
                    anchors.right: parent.left; anchors.rightMargin: -(grid.gutter - Style.stepItem)
                    y: -implicitHeight / 2
                    text: grid.nowWord()
                    color: Theme.accent
                    font.family: Style.uiFamily
                    font.pixelSize: Style.micro
                    font.weight: Font.DemiBold
                    font.features: { "tnum": 1 }
                }
                Rectangle { x: grid.gutter; width: parent.width - x; height: Style.hairline; color: Theme.accentTint(0.35) }
                Rectangle {
                    x: grid.gutter + Math.round(Math.max(0, nowLine.at) * grid.dayWidth)
                    y: -Style.hairline / 2
                    width: Math.round(grid.dayWidth); height: Style.stepHair; radius: height / 2
                    color: Theme.accent
                    Rectangle { anchors.verticalCenter: parent.verticalCenter; x: -width / 2; width: Sizes.dot; height: Sizes.dot; radius: width / 2; color: Theme.accent }
                }
            }
        }
        Travel { at: grid.offset; room: grid.room; onMoved: to => { grid.moved = true; grid.offset = to; } }
        Fades { view: hours; above: grid.offset; below: grid.room - grid.offset }
    }
}
