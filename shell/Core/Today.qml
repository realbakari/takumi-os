// Today: the Core grown into the date. The day, with the weather when it is on; clocks for other cities; the
// month with today in the accent (the arrows, Page Up and Page Down, or the wheel go to the months around it,
// and Home comes back); what is coming, timers counting down and reminders; and what your apps said earlier,
// newest first, as many as the room left allows. Typing anything opens the Palette with what you typed. The
// clocks, the weather and what is coming come from `takumi clock today` (docs/time.md), the 12- or 24-hour
// clock from ~/.config/takumi/clock.toml. See docs/shell.md.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import "../Look"
import "../Look/Arc.js" as Arc
import "../Look/Events.js" as Events
import "../Look/Messages.js" as Messages
import "../Parts"

FocusScope {
    id: today
    required property var core
    required property var notices
    property bool active: false
    property int most: Style.coreSurface         // the room it has on this screen (Core.qml)
    implicitWidth: Style.todayWidth
    implicitHeight: column.implicitHeight + Style.space(32)

    SystemClock { id: clock; precision: SystemClock.Minutes }
    property int offset: 0                       // months away from this one
    property string selectedDayKey: ""           // YYYY-M-D when a day in the month is clicked
    PanelRefresh { active: today.active; onRequested: { today.read(); today.readDays(); } }
    onActiveChanged: if (active) { offset = 0; selectedDayKey = ""; nowMs = Date.now(); clockFile.reload(); notices?.recall(); Qt.callLater(() => { if (today.active) today.forceActiveFocus(); }); }

    function dateKey(d) { return d.getFullYear() + "-" + (d.getMonth() + 1) + "-" + d.getDate(); }
    // The calendar's days in the months looked at, {key: items}, as `takumi calendar list` gives them: your events,
    // the calendars you follow, birthdays, reminders and timers. Kept month by month, so going back shows at once.
    property var calendarDays: ({})
    function monthKey(by) { const d = new Date(now.getFullYear(), now.getMonth() + by, 1); return d.getFullYear() + "-" + String(d.getMonth() + 1).padStart(2, "0"); }
    function readDays() { daysReader.running = false; daysReader.command = ["takumi", "calendar", "list", "--month", monthKey(offset)]; daysReader.running = true; }
    onOffsetChanged: if (active) readDays()
    Process {
        id: daysReader
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const got = Object.assign({}, today.calendarDays);
                    for (const w of JSON.parse(this.text).month.weeks) for (const d of w.days) got[d.date.split("-").map(Number).join("-")] = d.items.map(i => Events.thing(i, Words));
                    today.calendarDays = got;
                } catch (e) {}   // stopped for a newer month, or no Calendar here: what was read stays
            }
        }
    }
    function openDay(key) {
        const day = key.split("-").map(s => s.padStart(2, "0")).join("-");
        Quickshell.execDetached(["takumi", "calendar", "open", "week", day]);
        core.close();
    }
    readonly property var eventDayKeys: {
        const set = {};
        for (const key in calendarDays) if (calendarDays[key].length > 0) set[key] = true;
        for (const c of (info.coming ?? [])) {
            if (!c.at) continue;
            set[dateKey(new Date(c.at * 1000))] = true;
        }
        return set;
    }
    readonly property var selectedDayEvents: {
        if (!selectedDayKey) return [];
        if (calendarDays[selectedDayKey]) return calendarDays[selectedDayKey];
        return (info.coming ?? []).filter(c => c.at && dateKey(new Date(c.at * 1000)) === selectedDayKey)
                                  .map(c => ({ title: c.text || Words.tr("Timer"), start: "", time: moment(c.at), allday: false }));
    }

    readonly property var now: clock.date
    readonly property var month: new Date(now.getFullYear(), now.getMonth() + offset, 1)
    readonly property int firstDay: Qt.locale().firstDayOfWeek % 7      // 0 Sunday … 6 Saturday
    readonly property var days: {
        const y = month.getFullYear(), m = month.getMonth();
        const lead = (new Date(y, m, 1).getDay() - firstDay + 7) % 7;
        const out = [];
        // Whole weeks, as many as the month touches: no last row of next month's days alone.
        const cells = Math.ceil((lead + new Date(y, m + 1, 0).getDate()) / 7) * 7;
        for (let i = 0; i < cells; i++) {
            const d = new Date(y, m, 1 - lead + i);
            const key = dateKey(d);
            out.push({ n: d.getDate(), key: key, label: Words.date(d, "ddd d MMM"), inMonth: d.getMonth() === m,
                       isToday: d.toDateString() === now.toDateString(), hasEvent: !!eventDayKeys[key],
                       weekend: d.getDay() === 0 || d.getDay() === 6 });
        }
        return out;
    }
    readonly property var weekdays: {
        const out = [];
        for (let i = 0; i < 7; i++) out.push(Words.weekdayInitial((firstDay + i) % 7));
        return out;
    }
    // ISO 8601: the week with the year's first Thursday is week 1.
    function week(d) {
        const t = new Date(Date.UTC(d.getFullYear(), d.getMonth(), d.getDate()));
        t.setUTCDate(t.getUTCDate() + 4 - (t.getUTCDay() || 7));
        return Math.ceil(((t - new Date(Date.UTC(t.getUTCFullYear(), 0, 1))) / 86400000 + 1) / 7);
    }
    function when(at) { const d = new Date(at); return hm(d.getHours(), d.getMinutes()); }

    // The 12- or 24-hour clock: `format` in clock.toml (takumi clock format), else what takumi clock today
    // read from the language, else Qt's idea of it.
    property string fileFormat: ""
    FileView {
        id: clockFile
        path: Quickshell.env("HOME") + "/.config/takumi/clock.toml"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: { const m = text().match(/^format\s*=\s*"(12h|24h)"/m); today.fileFormat = m ? m[1] : ""; }
    }
    // When each phase starts, in minutes after midnight: [schedule] in phase.toml, as takumi phase current reads it.
    property var phaseStarts: [330, 480, 1050, 1230]
    FileView {
        path: Quickshell.env("HOME") + "/.config/takumi/phase.toml"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            const t = text(), next = today.phaseStarts.slice();
            ["dawn", "day", "dusk", "night"].forEach((name, i) => {
                const m = t.match(new RegExp("^" + name + "\\s*=\\s*\"(\\d{1,2}):(\\d{2})\"", "m"));
                if (m) next[i] = Number(m[1]) * 60 + Number(m[2]);
            });
            today.phaseStarts = next;
        }
    }
    readonly property bool twelve: fileFormat !== "" ? fileFormat === "12h"
        : info.format ? info.format === "12h" : Qt.locale().timeFormat(Locale.ShortFormat).toLowerCase().includes("ap")

    // Beside the month: {format, zone, city, offset, clocks: [{city, zone, offset, diff}], weather, coming: [{id,
    // kind, at, made, text}]}. Read once at start, when Today opens and every half minute while it is open, so
    // it shows at once and then catches up. Offsets are seconds east of UTC: the time anywhere is worked out
    // here from the computer's own clock. A new time zone also tells the JavaScript clock (Date.timeZoneUpdated).
    property var info: ({ clocks: [], weather: "", coming: [], offset: 0, zone: "" })
    function read() { if (!reader.running) reader.running = true; }
    Process {
        id: reader
        command: ["takumi", "clock", "today"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const v = JSON.parse(this.text);
                    if (today.info.zone !== "" && v.zone !== today.info.zone) Date.timeZoneUpdated();
                    today.info = v;
                } catch (e) {}
            }
        }
    }
    Component.onCompleted: read()
    Timer { interval: 30000; repeat: true; running: today.active; onTriggered: { today.nowMs = Date.now(); today.read(); if (today.offset === 0) today.readDays(); } }
    // A running timer counts down by the second while Today is open.
    property real nowMs: Date.now()
    // Today's own: a running timer first, then what is on now or still to come, soonest first; all-day things last.
    readonly property var coming: {
        const own = (info.coming ?? []).filter(c => c.at * 1000 > nowMs - 60000);
        const day = (calendarDays[dateKey(now)] ?? []).filter(i => i.source !== "timer" && i.source !== "reminder")
            .map(i => ({ kind: "event", text: i.title, allday: i.allday, at: i.allday ? 0 : new Date(i.start).getTime() / 1000,
                         until: i.allday ? 0 : new Date(i.end || i.start).getTime() / 1000 }))
            .filter(i => i.allday || i.until * 1000 > nowMs);
        const rank = c => c.kind === "timer" ? 0 : c.allday ? 2 : 1;
        return own.concat(day).sort((a, b) => rank(a) - rank(b) || a.at - b.at).slice(0, 3).map(c => Object.assign({ key: [c.kind, c.at, c.text].join(" ") }, c));
    }
    Timer { interval: 1000; repeat: true; running: today.active && today.coming.some(c => c.kind === "timer"); onTriggered: today.nowMs = Date.now() }

    function pad(n) { return (n < 10 ? "0" : "") + n; }
    function hm(h, m) { return twelve ? ((h + 11) % 12 + 1) + ":" + pad(m) + (h < 12 ? "\u00a0AM" : "\u00a0PM") : pad(h) + ":" + pad(m); }
    function dayOf(secs, off) { return Math.floor((Math.floor(secs) + off) / 86400); }
    function timeAt(secs, off) { const s = ((Math.floor(secs) + off) % 86400 + 86400) % 86400; return hm(Math.floor(s / 3600), Math.floor(s % 3600 / 60)); }
    // A reminder's moment: "15:00", "Tomorrow 09:00", "Fri 18:00", "12 Nov 09:00".
    function moment(secs) {
        const d = dayOf(secs, info.offset ?? 0) - dayOf(nowMs / 1000, info.offset ?? 0), t = timeAt(secs, info.offset ?? 0);
        if (d === 0) return t;
        if (d === 1) return Words.tr("Tomorrow {time}", { time: t });
        if (d > 1 && d < 7) return Words.locale.dayName(((dayOf(secs, info.offset ?? 0) + 4) % 7 + 7) % 7, Locale.ShortFormat) + " " + t;
        return Words.date(new Date(secs * 1000), "d MMM ") + t;
    }
    // A timer's time left: "4:05", "1:02:05".
    function remaining(secs) {
        const s = Math.max(0, Math.round(secs - nowMs / 1000)), h = Math.floor(s / 3600), m = Math.floor(s % 3600 / 60);
        return (h > 0 ? h + ":" + pad(m) : String(m)) + ":" + pad(s % 60);
    }

    // The day, the month and what is coming go first. Where the screen is small or the text large, the clocks for other
    // cities and then the day's light show only when there is room for them; the earlier messages take what is left,
    // three at most, and do not show when none fits.
    function tall(items) { return items.reduce((sum, i) => sum + (i.visible ? i.height + column.spacing : 0), 0); }
    readonly property real spare: most - Style.space(32) + column.spacing - rule.height - column.spacing - tall([dayLine, nav, monthGrid, pickedBar, comingCol])
    readonly property bool cityRoom: clocksRow.cities.length > 0 && spare >= clocksRow.height + column.spacing
    readonly property bool lightRoom: spare - (cityRoom ? clocksRow.height + column.spacing : 0) >= solarArc.height + column.spacing
    readonly property int earlierRow: Style.space(40)
    readonly property int earlierGap: Style.space(6)
    readonly property int earlierRows: {
        const room = spare - (cityRoom ? clocksRow.height + column.spacing : 0) - (lightRoom ? solarArc.height + column.spacing : 0) - column.spacing
                   - earlierLabel.implicitHeight;
        return Math.max(0, Math.min(3, Math.floor(room / (earlierRow + earlierGap))));
    }
    readonly property var heard: notices?.today(+now) ?? []     // of today, by the minute
    readonly property var earlier: Messages.different(heard, earlierRows)

    Keys.onPressed: event => {
        switch (event.key) {
        case Qt.Key_Escape: core.close(); break;
        case Qt.Key_Left: case Qt.Key_PageUp: offset--; break;
        case Qt.Key_Right: case Qt.Key_PageDown: offset++; break;
        case Qt.Key_Home: offset = 0; selectedDayKey = ""; break;
        case Qt.Key_Return: case Qt.Key_Enter: case Qt.Key_Down: core.messages(); break;
        default:
            if (event.text.length === 1 && event.text > " " && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))) { core.search(event.text); break; }
            return;
        }
        event.accepted = true;
    }
    WheelHandler {
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        property real acc: 0
        onWheel: event => {
            acc += event.angleDelta.y;
            if (Math.abs(acc) >= 120) { today.offset += acc > 0 ? -1 : 1; acc = 0; }
        }
    }

    // A line that can be pressed: what is in it stands on the panel's own text edge, its light reaches a step past it on
    // both sides. Every word on the panel itself starts on that one edge (only what is on the day's arc is inside it).
    component Line: Pressable {
        default property alias held: inner.data
        x: -Style.stepItem
        width: parent ? parent.width + 2 * Style.stepItem : 0
        radius: Style.rowRadius
        Item { id: inner; anchors { fill: parent; leftMargin: Style.stepItem; rightMargin: Style.stepItem } }
    }
    readonly property int markBox: Style.sectionHeight   // the column the small marks and the apps' icons are centred in

    Column {
        id: column
        x: Style.stepBlock; y: Style.stepBlock
        width: parent.width - 2 * Style.stepBlock
        spacing: Style.stepGroup

        // The day itself, and the weather when it is on (a press opens the Palette on "weather").
        Item {
            id: dayLine
            width: parent.width; height: dayName.implicitHeight + date.implicitHeight + Style.space(2)
            Label { id: dayName; micro: true; text: Words.locale.dayName(today.now.getDay(), Locale.LongFormat) }
            Label {
                id: weather
                visible: text !== ""
                anchors { right: parent.right; baseline: dayName.baseline }
                width: Math.min(implicitWidth, parent.width - dayName.implicitWidth - Style.stepGroup)
                horizontalAlignment: Text.AlignRight
                text: today.info.weather ?? ""
                font.pixelSize: Style.caption; dim: Style.textDim
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: today.core.search("weather") }
            }
            Label {
                id: date
                anchors.top: dayName.bottom; anchors.topMargin: Style.space(2)
                text: Words.date(today.now, "d MMMM")
                font.pixelSize: Style.space(26); font.weight: Font.Light; tracked: false; font.letterSpacing: -0.4
            }
            Label { anchors { right: parent.right; baseline: date.baseline } text: Words.tr("Week {n}", { n: today.week(today.now) }); font.pixelSize: Style.caption; dim: Style.textFaint }
        }

        // The day's arc: the sun's path over the horizon from dawn to nightfall and under it through the
        // night, the part already travelled in the accent, and an orb where the clock is now (a disc by
        // day, a ring by night). The hours are the phases' own (phase.toml): the arc leaves the horizon
        // when dawn starts and meets it again when night does, with a mark where day and dusk begin.
        // A press opens the themes.
        Pressable {
            id: solarArc
            visible: today.lightRoom
            width: parent.width; height: Style.solarHeight; radius: Style.rowRadius; raised: true
            accessibleName: Words.tr("Phase {phase}. Open the themes", { phase: Words.tr(Theme.phase) })
            color: pressed ? Theme.tint(Style.fillPressed) : hovered ? Theme.tint(Style.fillTile + Style.fillHover) : Theme.tint(Style.fillTile)
            onClicked: today.core.search("theme")
            readonly property int minute: today.now.getHours() * 60 + today.now.getMinutes()
            readonly property int up: today.phaseStarts[0]        // dawn starts: the sun leaves the horizon
            readonly property int down: today.phaseStarts[3]      // night starts: it meets it again
            readonly property bool above: minute >= up && minute < down
            // Where a minute of the day is on the arc, in the arc's own coordinates (Look/Arc.js).
            function at(m, w, h) { const p = Arc.at(m, up, down, w, h, Style.space(5)); return Qt.point(p.x, p.y); }
            function clockWords(m) { return Style.formatTime(new Date(2000, 0, 1, Math.floor(m / 60), m % 60)); }
            Item {
                id: solarHead
                anchors { left: parent.left; right: parent.right; top: parent.top; leftMargin: Style.space(12); rightMargin: Style.space(12); topMargin: Style.space(9) }
                height: Style.space(16)
                Label { id: lightWord; anchors { left: parent.left; verticalCenter: parent.verticalCenter } micro: true; text: Words.tr("Today’s light") }
                Label {
                    anchors { right: parent.right; baseline: lightWord.baseline }
                    font.pixelSize: Style.caption; dim: Style.textDim
                    text: Words.tr(Theme.phase.charAt(0).toUpperCase() + Theme.phase.slice(1)) + " · " + Theme.title
                }
            }
            Canvas {
                id: arc
                anchors { left: parent.left; right: parent.right; top: solarHead.bottom; leftMargin: Style.space(12); rightMargin: Style.space(12); topMargin: Style.space(6) }
                height: Style.solarPath
                readonly property var redraw: [solarArc.minute, solarArc.up, solarArc.down, today.phaseStarts, Theme.revision, width, today.active]
                onRedrawChanged: requestPaint()
                onPaint: {
                    const ctx = getContext("2d"), w = width, h = height;
                    const ink = (c, a) => "rgba(" + Math.round(c.r * 255) + "," + Math.round(c.g * 255) + "," + Math.round(c.b * 255) + "," + a + ")";
                    ctx.clearRect(0, 0, w, h);
                    ctx.lineCap = "round"; ctx.lineJoin = "round";
                    // The horizon.
                    ctx.strokeStyle = ink(Theme.foreground, 0.16); ctx.lineWidth = 1;
                    ctx.beginPath(); ctx.moveTo(0, Math.round(h * 0.6) + 0.5); ctx.lineTo(w, Math.round(h * 0.6) + 0.5); ctx.stroke();
                    // An hour scale under the horizon, as on an instrument: a short tick every three hours, a
                    // longer one at midnight, 6, noon and 18; the hours already past in the accent.
                    for (let hr = 0; hr <= 24; hr += 3) {
                        const x = Math.floor(Math.min(w - 0.5, Math.max(0.5, w * hr / 24))) + 0.5, major = hr % 6 === 0;
                        ctx.strokeStyle = hr * 60 <= solarArc.minute ? ink(Theme.accent, major ? 0.6 : 0.4) : ink(Theme.foreground, major ? 0.28 : 0.16);
                        ctx.beginPath(); ctx.moveTo(x, Math.round(h * 0.6) + 2); ctx.lineTo(x, Math.round(h * 0.6) + (major ? 7 : 4)); ctx.stroke();
                    }
                    // The whole path, quietly; then the part of today already travelled.
                    const trace = (from, to, style, width) => {
                        ctx.strokeStyle = style; ctx.lineWidth = width; ctx.beginPath();
                        for (let m = from; m <= to; m += 6) { const p = solarArc.at(Math.min(m, 1439), w, h); if (m === from) ctx.moveTo(p.x, p.y); else ctx.lineTo(p.x, p.y); }
                        const end = solarArc.at(Math.min(to, 1439), w, h); ctx.lineTo(end.x, end.y); ctx.stroke();
                    };
                    trace(0, 1439, ink(Theme.foreground, 0.2), 1.5);
                    trace(0, solarArc.minute, ink(Theme.accent, 0.95), 2);
                    // Where day and dusk begin, on the path itself.
                    for (const m of [today.phaseStarts[1], today.phaseStarts[2]]) {
                        const p = solarArc.at(m, w, h);
                        ctx.fillStyle = m <= solarArc.minute ? ink(Theme.accent, 1) : ink(Theme.foreground, 0.45);
                        ctx.beginPath(); ctx.arc(p.x, p.y, 2.2, 0, Math.PI * 2); ctx.fill();
                    }
                }
                // Now: a disc while the sun is up, a ring through the night, in a soft halo that holds still (the
                // clock moving it along the path is the only motion here).
                Item {
                    readonly property point here: solarArc.at(solarArc.minute, arc.width, arc.height)
                    x: here.x; y: here.y
                    Behavior on x { NumberAnimation { duration: Style.slide; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.easeMove } }
                    Behavior on y { NumberAnimation { duration: Style.slide; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.easeMove } }
                    Rectangle {
                        anchors.centerIn: parent
                        width: Style.solarOrb * 2.4; height: width; radius: width / 2
                        color: Theme.accentTint(0.16)
                    }
                    Rectangle {
                        anchors.centerIn: parent
                        width: Style.solarOrb; height: width; radius: width / 2
                        color: solarArc.above ? Theme.accent : Theme.surface
                        border.width: solarArc.above ? 0 : 2; border.color: Theme.accent
                    }
                }
            }
            // Under the horizon's two crossings: when the light comes and when it goes.
            Item {
                anchors { left: arc.left; right: arc.right; bottom: parent.bottom; bottomMargin: Style.space(8) }
                height: Style.space(14)
                Repeater {
                    model: [{ word: Words.tr("Dawn"), m: solarArc.up, lit: Theme.phase === "dawn" }, { word: Words.tr("Night"), m: solarArc.down, lit: Theme.phase === "night" }]
                    delegate: Label {
                        required property var modelData
                        x: Math.max(0, Math.min(parent.width - implicitWidth, Math.round(parent.width * modelData.m / 1440 - implicitWidth / 2)))
                        anchors.verticalCenter: parent.verticalCenter
                        text: modelData.word + " " + solarArc.clockWords(modelData.m); font.pixelSize: Style.micro
                        dim: modelData.lit ? 0.92 : Style.textMicro; elide: Text.ElideNone
                    }
                }
            }
        }

        // Clocks for other cities, three at most: the city, its time, how far ahead or behind. A press opens the
        // Palette on "clock", where they are added and taken out.
        Row {
            id: clocksRow
            readonly property var cities: (today.info.clocks ?? []).slice(0, 3)
            visible: today.cityRoom
            width: parent.width
            spacing: Style.stepBlock
            Repeater {
                model: clocksRow.cities
                delegate: Item {
                    id: cityClock
                    required property var modelData
                    readonly property real secs: today.now.getTime() / 1000
                    readonly property int dayDiff: today.dayOf(secs, modelData.offset) - today.dayOf(secs, today.info.offset ?? 0)
                    width: (clocksRow.width - clocksRow.spacing * (clocksRow.cities.length - 1)) / clocksRow.cities.length
                    height: cityLine.height
                    Line {
                        id: cityLine
                        height: cityName.implicitHeight + cityTime.implicitHeight + Style.stepGroup
                        accessibleName: cityClock.modelData.city + " " + cityTime.text + ", " + cityClock.modelData.diff
                        onClicked: today.core.search("clock")
                        // The place, its time under it. How far ahead it is stands at the end of the place's line, or of the
                        // time's when the name is long: neither is ever cut short for it.
                        Label { id: cityName; y: Style.stepSnug; width: parent.width - (cityDiff.onName ? cityDiff.implicitWidth + Style.stepSnug : 0); micro: true; text: cityClock.modelData.city
                            TextMetrics { id: cityWords; font: cityName.font; text: cityName.text } }
                        Label {
                            id: cityDiff
                            readonly property bool onName: cityWords.advanceWidth + implicitWidth + Style.stepSnug <= parent.width
                            anchors { right: parent.right; baseline: onName ? cityName.baseline : cityTime.baseline }
                            visible: onName || cityTime.implicitWidth + implicitWidth + Style.stepSnug <= parent.width
                            micro: true; dim: Style.textFaint; elide: Text.ElideNone; text: cityClock.modelData.diff
                        }
                        Label {
                            id: cityTime; anchors.top: cityName.bottom
                            width: Math.min(implicitWidth, parent.width)
                            text: today.timeAt(cityClock.secs, cityClock.modelData.offset)
                                  + (cityClock.dayDiff > 0 ? " +1" : cityClock.dayDiff < 0 ? " −1" : "")
                        }
                    }
                }
            }
        }

        // The month shown, and the way to the ones around it.
        Item {
            id: nav
            width: parent.width; height: Style.space(30)
            Label {
                anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                text: today.month.getFullYear() !== today.now.getFullYear() ? Words.date(today.month, "MMMM yyyy")
                      : Words.locale.standaloneMonthName(today.month.getMonth(), Locale.LongFormat)
                font.weight: Font.DemiBold
            }
            Row {
                anchors { right: parent.right; rightMargin: -Style.stepSnug; verticalCenter: parent.verticalCenter }   // the arrows, not their discs, on the edge
                spacing: Style.stepTight
                Pressable {
                    visible: today.offset !== 0 || today.selectedDayKey !== ""
                    width: back.implicitWidth + Style.space(18); height: Style.space(28); radius: height / 2
                    accessibleName: Words.tr("Back to today")
                    onClicked: { today.offset = 0; today.selectedDayKey = ""; }
                    Label { id: back; anchors.centerIn: parent; text: Words.tr("Today"); font.pixelSize: Style.caption; dim: Style.textDim }
                }
                Pressable {
                    width: Style.space(28); height: width; radius: width / 2
                    accessibleName: Words.tr("Previous month")
                    onClicked: today.offset--
                    Icon { anchors.centerIn: parent; name: "chevron"; size: Style.iconSmall; rotation: 180 }
                }
                Pressable {
                    width: Style.space(28); height: width; radius: width / 2
                    accessibleName: Words.tr("Next month")
                    onClicked: today.offset++
                    Icon { anchors.centerIn: parent; name: "chevron"; size: Style.iconSmall }
                }
            }
        }

        Column {
            id: monthGrid
            width: parent.width
            spacing: Style.space(4)
            Row {
                Repeater {
                    model: today.weekdays
                    delegate: Label {
                        required property var modelData
                        width: column.width / 7; horizontalAlignment: Text.AlignHCenter
                        micro: true; text: modelData
                    }
                }
            }
            Grid {
                columns: 7
                Repeater {
                    model: today.days
                    delegate: Pressable {
                        id: dayCell
                        required property var modelData
                        readonly property bool picked: today.selectedDayKey === modelData.key
                        width: column.width / 7; height: Style.dayCell
                        radius: height / 2
                        accessibleName: modelData.label + (modelData.isToday ? ", " + Words.tr("Today") : "") + (today.eventDayKeys[modelData.key] ? ", " + Words.n((today.calendarDays[modelData.key] ?? [0]).length, "{n} thing", "{n} things") : "")
                        color: "transparent"
                        onClicked: today.selectedDayKey = picked ? "" : modelData.key
                        Rectangle {
                            anchors.centerIn: parent
                            width: Style.dayCell - Style.space(4); height: width; radius: width / 2
                            color: dayCell.modelData.isToday ? Theme.accent
                                 : dayCell.picked ? Theme.accentTint(Style.fillTileOn)
                                 : dayCell.hovered ? Theme.tint(Style.fillHover * 2) : "transparent"
                            border.width: dayCell.picked && !dayCell.modelData.isToday ? Style.hairline : 0
                            border.color: Theme.accentTint(Style.rimLit)
                        }
                        Label {
                            anchors.centerIn: parent
                            text: dayCell.modelData.n
                            font.weight: dayCell.modelData.isToday || dayCell.picked ? Font.DemiBold : Font.Medium
                            color: dayCell.modelData.isToday ? Theme.accentInk
                                 : dayCell.picked ? Theme.accent
                                 : Theme.withAlpha(Theme.foreground, !dayCell.modelData.inMonth ? Style.textAway : dayCell.modelData.weekend ? Style.textDim : 0.92)
                        }
                        Rectangle {
                            visible: dayCell.modelData.hasEvent && !dayCell.modelData.isToday
                            anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: Style.space(3) }
                            width: Style.space(4); height: width; radius: width / 2
                            color: Theme.withAlpha(Theme.foreground, Style.textMicro)   // a mark, not a signal: the accent is today's
                        }
                    }
                }
            }
        }

        // The day you picked: its things, each with its hour, three at most and how many more; or "Nothing scheduled".
        // A press on one opens Calendar on that day. Beside its name, the way to add a reminder.
        Column {
            id: pickedBar
            visible: today.selectedDayKey !== ""
            width: parent.width
            spacing: Style.space(2)
            readonly property var pickedDay: today.days.find(d => d.key === today.selectedDayKey) ?? null
            readonly property var things: today.selectedDayEvents
            Item {
                width: parent.width; height: addRem.height
                Label {
                    anchors { left: parent.left; right: addRem.left; rightMargin: Style.space(8); verticalCenter: parent.verticalCenter }
                    font.pixelSize: Style.caption; dim: Style.textDim
                    text: (pickedBar.pickedDay ? pickedBar.pickedDay.label : "")
                          + (pickedBar.things.length === 0 ? " · " + Words.tr("Nothing scheduled") : "")
                }
                Pressable {
                    id: addRem
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    width: addRemLbl.implicitWidth + Style.space(16); height: Style.space(24); radius: height / 2
                    accessibleName: Words.tr("Add reminder")
                    color: pressed ? Theme.tint(Style.fillPressed) : hovered ? Theme.accentTint(0.24) : Theme.accentTint(0.14)
                    onClicked: today.core.search("remind ")
                    Label { id: addRemLbl; anchors.centerIn: parent; text: Words.tr("Add reminder"); font.pixelSize: Style.caption; color: Theme.accent }
                }
            }
            Repeater {
                model: pickedBar.things.slice(0, pickedBar.things.length > 3 ? 2 : 3)
                delegate: Line {
                    id: thing
                    required property var modelData
                    height: Style.space(24)
                    radius: Style.slotRadius
                    accessibleName: modelData.title + ", " + modelData.time
                    onClicked: today.openDay(today.selectedDayKey)
                    Label {
                        anchors { left: parent.left; right: thingWhen.left; rightMargin: Style.stepItem; verticalCenter: parent.verticalCenter }
                        text: thing.modelData.title
                        font.pixelSize: Style.caption
                    }
                    Label {
                        id: thingWhen
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        text: thing.modelData.time
                        font.pixelSize: Style.caption; dim: Style.textDim
                    }
                }
            }
            Label {
                visible: pickedBar.things.length > 3
                font.pixelSize: Style.caption; dim: Style.textDim
                text: Words.n(pickedBar.things.length - 2, "{n} more", "{n} more")
            }
        }

        Rectangle { id: rule; visible: comingCol.visible || earlierCol.visible; width: parent.width; height: Style.hairline; color: Theme.tint(Style.lineHair) }

        // What is coming: timers counting down, with a line that shortens as they run, and reminders with their
        // moment. Three at most; a press opens the Palette on them, where each can be stopped or cancelled.
        Column {
            id: comingCol
            visible: today.coming.length > 0
            width: parent.width
            spacing: Style.space(4)
            Label { micro: true; text: Words.tr("Coming up") }
            Repeater {
                // Worked out again each second a timer runs: a row stays the same one, or a press on it would be lost
                model: ScriptModel { values: today.coming; objectProp: "key" }
                delegate: Line {
                    id: soon
                    required property var modelData
                    readonly property bool isTimer: modelData.kind === "timer"
                    readonly property bool isEvent: modelData.kind === "event"
                    readonly property bool begun: isEvent && !modelData.allday && modelData.at * 1000 <= today.nowMs
                    readonly property string words: modelData.text !== "" ? modelData.text : Words.tr("Timer")
                    readonly property string when: isTimer ? today.remaining(modelData.at) : isEvent && modelData.allday ? Words.tr("All day")
                        : begun ? Words.tr("until {time}", { time: today.moment(modelData.until) }) : today.moment(modelData.at)
                    height: Style.space(30)
                    accessibleName: words + ", " + (isTimer ? Words.tr("{time} left", { time: when }) : when)
                    onClicked: if (isEvent) today.openDay(today.dateKey(today.now)); else today.core.search(isTimer ? "timer" : "reminders")
                    Icon { x: (today.markBox - width) / 2; anchors.verticalCenter: parent.verticalCenter; name: soon.isTimer ? "clock" : soon.isEvent ? "calendar" : "bell"; size: Style.iconSmall }
                    Label {
                        anchors { left: parent.left; leftMargin: today.markBox + Style.stepItem; right: soonWhen.left; rightMargin: Style.stepItem; verticalCenter: parent.verticalCenter }
                        text: soon.words
                    }
                    Label {
                        id: soonWhen
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        text: soon.when
                        color: soon.isTimer ? Theme.foreground : Theme.withAlpha(Theme.foreground, Style.textDim)
                        font.weight: soon.isTimer ? Font.DemiBold : Font.Medium
                    }
                    Rectangle {
                        visible: soon.isTimer
                        anchors { left: parent.left; bottom: parent.bottom }
                        height: Style.space(2); radius: height / 2
                        color: Theme.accentTint(0.5)
                        width: parent.width * Math.max(0, Math.min(1,
                               (soon.modelData.at - today.nowMs / 1000) / Math.max(1, soon.modelData.at - soon.modelData.made)))
                    }
                }
            }
        }

        // What your apps said, newest first, in the room that is left.
        Column {
            id: earlierCol
            readonly property bool none: today.heard.length === 0
            visible: today.earlierRows > 0
            width: parent.width
            spacing: today.earlierGap
            // The way to everything apps said today (Core/Messages.qml); Enter anywhere in Today goes there too.
            Item {
                id: earlierLabel
                width: parent.width; implicitHeight: Math.max(earlierWord.implicitHeight, Style.space(22)); height: implicitHeight
                Label { id: earlierWord; anchors { left: parent.left; verticalCenter: parent.verticalCenter } micro: true; text: Words.tr("Earlier") }
                Pressable {
                    visible: !earlierCol.none
                    anchors { right: parent.right; rightMargin: -Style.stepItem; verticalCenter: parent.verticalCenter }
                    width: allRow.implicitWidth + Style.stepBlock; height: Style.space(22); radius: height / 2
                    accessibleName: Words.tr("Everything today")
                    onClicked: today.core.messages()
                    Row {
                        id: allRow
                        anchors.centerIn: parent
                        spacing: Style.space(2)
                        Label { anchors.verticalCenter: parent.verticalCenter; text: Words.tr("Everything today"); font.pixelSize: Style.caption; dim: Style.textDim }
                        Icon { anchors.verticalCenter: parent.verticalCenter; name: "chevron"; size: Style.iconSmall }
                    }
                }
            }
            Label { visible: earlierCol.none; text: Words.tr("Nothing from your apps yet"); font.pixelSize: Style.caption; dim: Style.textFaint }
            Repeater {
                model: today.earlier
                delegate: Line {
                    id: said
                    required property var modelData
                    height: today.earlierRow
                    accessibleName: [modelData.summary, Faces.sender(modelData.app), today.when(modelData.at)].filter(w => w).join(", ")
                    onClicked: today.core.messages()
                    AppIcon {
                        anchors.verticalCenter: parent.verticalCenter
                        size: today.markBox; name: Faces.sender(said.modelData.app)
                        source: Faces.find(said.modelData.icon) || Faces.iconOf(said.modelData.entry || said.modelData.app)
                    }
                    Column {
                        anchors { left: parent.left; leftMargin: today.markBox + Style.stepItem; right: parent.right; verticalCenter: parent.verticalCenter }
                        Label { width: parent.width; text: said.modelData.summary || Faces.sender(said.modelData.app); font.weight: Font.DemiBold }
                        Label { width: parent.width; font.pixelSize: Style.caption; dim: Style.textDim
                            text: [said.modelData.summary ? Faces.sender(said.modelData.app) : "", today.when(said.modelData.at)].filter(w => w).join(" · ") }
                    }
                }
            }
        }
    }
}
