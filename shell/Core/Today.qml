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
import "../Parts"

FocusScope {
    id: today
    required property var core
    required property var notices
    property bool active: false
    implicitWidth: Style.todayWidth
    implicitHeight: column.implicitHeight + Style.space(32)

    SystemClock { id: clock; precision: SystemClock.Minutes }
    property int offset: 0                       // months away from this one
    property string selectedDayKey: ""           // YYYY-M-D when a day in the month is clicked
    onActiveChanged: if (active) { offset = 0; selectedDayKey = ""; nowMs = Date.now(); clockFile.reload(); read(); Qt.callLater(() => today.forceActiveFocus()); }

    function dateKey(d) { return d.getFullYear() + "-" + (d.getMonth() + 1) + "-" + d.getDate(); }
    readonly property var eventDayKeys: {
        const set = {};
        for (const c of (info.coming ?? [])) {
            if (!c.at) continue;
            set[dateKey(new Date(c.at * 1000))] = true;
        }
        return set;
    }
    readonly property var selectedDayEvents: {
        if (!selectedDayKey) return [];
        return (info.coming ?? []).filter(c => c.at && dateKey(new Date(c.at * 1000)) === selectedDayKey).slice(0, 3);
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
            out.push({ n: d.getDate(), key: key, label: Qt.formatDate(d, "ddd d MMM"), inMonth: d.getMonth() === m,
                       isToday: d.toDateString() === now.toDateString(), hasEvent: !!eventDayKeys[key],
                       weekend: d.getDay() === 0 || d.getDay() === 6 });
        }
        return out;
    }
    readonly property var weekdays: {
        const out = [];
        for (let i = 0; i < 7; i++) out.push(Qt.locale().dayName((firstDay + i) % 7, Locale.NarrowFormat));
        return out;
    }
    // ISO 8601: the week with the year's first Thursday is week 1.
    function week(d) {
        const t = new Date(Date.UTC(d.getFullYear(), d.getMonth(), d.getDate()));
        t.setUTCDate(t.getUTCDate() + 4 - (t.getUTCDay() || 7));
        return Math.ceil(((t - new Date(Date.UTC(t.getUTCFullYear(), 0, 1))) / 86400000 + 1) / 7);
    }
    function iconFor(icon) { return !icon ? "" : (icon.startsWith("/") || icon.includes("://")) ? icon : Quickshell.hasThemeIcon(icon) ? Quickshell.iconPath(icon, true) : ""; }
    function when(at) {
        const d = new Date(at), f = twelve ? "h:mm AP" : "HH:mm";
        if (d.toDateString() === now.toDateString()) return Qt.formatTime(d, f);
        const y = new Date(now.getFullYear(), now.getMonth(), now.getDate() - 1);
        return d.toDateString() === y.toDateString() ? Words.tr("Yesterday {time}", { time: Qt.formatTime(d, f) }) : Qt.formatDate(d, "d MMM ") + Qt.formatTime(d, f);
    }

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
    Timer { interval: 30000; repeat: true; running: today.active; onTriggered: today.read() }
    // A running timer counts down by the second while Today is open.
    property real nowMs: Date.now()
    readonly property var coming: (info.coming ?? []).filter(c => c.at * 1000 > nowMs - 60000).slice(0, 3)
    Timer { interval: 1000; repeat: true; running: today.active && today.coming.some(c => c.kind === "timer"); onTriggered: today.nowMs = Date.now() }

    function pad(n) { return (n < 10 ? "0" : "") + n; }
    function hm(h, m) { return twelve ? ((h + 11) % 12 + 1) + ":" + pad(m) + (h < 12 ? " AM" : " PM") : pad(h) + ":" + pad(m); }
    function dayOf(secs, off) { return Math.floor((Math.floor(secs) + off) / 86400); }
    function timeAt(secs, off) { const s = ((Math.floor(secs) + off) % 86400 + 86400) % 86400; return hm(Math.floor(s / 3600), Math.floor(s % 3600 / 60)); }
    // A reminder's moment: "15:00", "Tomorrow 09:00", "Fri 18:00", "12 Nov 09:00".
    function moment(secs) {
        const d = dayOf(secs, info.offset ?? 0) - dayOf(nowMs / 1000, info.offset ?? 0), t = timeAt(secs, info.offset ?? 0);
        if (d === 0) return t;
        if (d === 1) return Words.tr("Tomorrow {time}", { time: t });
        if (d > 1 && d < 7) return Qt.locale().dayName(((dayOf(secs, info.offset ?? 0) + 4) % 7 + 7) % 7, Locale.ShortFormat) + " " + t;
        return Qt.formatDate(new Date(secs * 1000), "d MMM ") + t;
    }
    // A timer's time left: "4:05", "1:02:05".
    function remaining(secs) {
        const s = Math.max(0, Math.round(secs - nowMs / 1000)), h = Math.floor(s / 3600), m = Math.floor(s % 3600 / 60);
        return (h > 0 ? h + ":" + pad(m) : String(m)) + ":" + pad(s % 60);
    }

    // The Core's surface is Style.coreSurface tall. The day, the clocks, the month and what is coming go first;
    // the earlier messages take the room that is left, three at most, and do not show when none fits.
    readonly property int earlierRow: Style.space(40)
    readonly property int earlierGap: Style.space(6)
    readonly property int earlierRows: {
        const shown = [dayLine, solarArc, clocksRow, nav, monthGrid, pickedBar, rule, comingCol].filter(i => i.visible);
        const used = shown.reduce((sum, i) => sum + i.height, 0) + column.spacing * shown.length;
        const room = Style.coreSurface - Style.space(32) - used - earlierLabel.implicitHeight;
        return Math.max(0, Math.min(3, Math.floor(room / (earlierRow + earlierGap))));
    }
    readonly property var earlier: (notices?.recent ?? []).slice(0, earlierRows)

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

    Column {
        id: column
        x: Style.space(16); y: Style.space(16)
        width: parent.width - Style.space(32)
        spacing: Style.space(12)

        // The day itself, and the weather when it is on (a press opens the Palette on "weather").
        Item {
            id: dayLine
            width: parent.width; height: dayName.implicitHeight + date.implicitHeight + Style.space(2)
            Label { id: dayName; micro: true; text: Qt.locale().dayName(today.now.getDay(), Locale.LongFormat) }
            Label {
                id: weather
                visible: text !== ""
                anchors { right: parent.right; verticalCenter: dayName.verticalCenter }
                width: Math.min(implicitWidth, parent.width - dayName.implicitWidth - Style.space(12))
                horizontalAlignment: Text.AlignRight
                text: today.info.weather ?? ""
                font.pixelSize: Style.caption; dim: Style.textDim
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: today.core.search("weather") }
            }
            Label {
                id: date
                anchors.top: dayName.bottom; anchors.topMargin: Style.space(2)
                text: today.now.getDate() + " " + Qt.locale().standaloneMonthName(today.now.getMonth(), Locale.LongFormat)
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
                Label { anchors { left: parent.left; verticalCenter: parent.verticalCenter } micro: true; text: Words.tr("Today's light") }
                Label {
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    font.pixelSize: Style.caption; dim: Style.textDim
                    text: Theme.phase.charAt(0).toUpperCase() + Theme.phase.slice(1) + " · " + Theme.title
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
            visible: cities.length > 0
            width: parent.width
            spacing: Style.space(6)
            Repeater {
                model: clocksRow.cities
                delegate: Pressable {
                    id: cityClock
                    required property var modelData
                    readonly property real secs: today.now.getTime() / 1000
                    readonly property int dayDiff: today.dayOf(secs, modelData.offset) - today.dayOf(secs, today.info.offset ?? 0)
                    width: (clocksRow.width - clocksRow.spacing * (clocksRow.cities.length - 1)) / clocksRow.cities.length
                    height: cityName.implicitHeight + cityTime.implicitHeight + Style.space(12)
                    radius: Style.rowRadius
                    accessibleName: modelData.city + " " + cityTime.text + ", " + modelData.diff
                    onClicked: today.core.search("clock")
                    // The place and how far ahead it is on one line, its time under them: the difference never
                    // has to share a line with the time, so neither is cut short.
                    Label { id: cityName; x: Style.space(8); y: Style.space(6); width: parent.width - Style.space(16) - cityDiff.implicitWidth - Style.space(6); elide: Text.ElideRight; micro: true; text: cityClock.modelData.city }
                    Label { id: cityDiff; anchors.right: parent.right; anchors.rightMargin: Style.space(8); anchors.baseline: cityName.baseline; micro: true; dim: Style.textFaint; text: cityClock.modelData.diff }
                    Label {
                        id: cityTime; x: Style.space(8); anchors.top: cityName.bottom
                        width: parent.width - Style.space(16); elide: Text.ElideRight
                        text: today.timeAt(cityClock.secs, cityClock.modelData.offset)
                              + (cityClock.dayDiff > 0 ? " +1" : cityClock.dayDiff < 0 ? " −1" : "")
                    }
                }
            }
        }

        // The month shown, and the way to the ones around it.
        Item {
            id: nav
            width: parent.width; height: Style.space(30)
            Label {
                anchors { left: parent.left; leftMargin: Style.space(4); verticalCenter: parent.verticalCenter }
                text: Qt.locale().standaloneMonthName(today.month.getMonth(), Locale.LongFormat)
                      + (today.month.getFullYear() !== today.now.getFullYear() ? " " + today.month.getFullYear() : "")
                font.weight: Font.DemiBold
            }
            Row {
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                spacing: Style.space(4)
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
                        accessibleName: modelData.label + (modelData.isToday ? ", today" : "")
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
                                 : Theme.withAlpha(Theme.foreground, !dayCell.modelData.inMonth ? 0.26 : dayCell.modelData.weekend ? Style.textDim : 0.92)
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

        // The day you picked: what is set for it, or "Nothing scheduled", and the way to add a reminder.
        Row {
            id: pickedBar
            visible: today.selectedDayKey !== ""
            width: parent.width
            spacing: Style.space(8)
            readonly property var pickedDay: today.days.find(d => d.key === today.selectedDayKey) ?? null
            Label {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - addRem.width - parent.spacing
                font.pixelSize: Style.caption; dim: Style.textDim
                text: {
                    const lbl = pickedBar.pickedDay ? pickedBar.pickedDay.label : "";
                    const ev = today.selectedDayEvents;
                    return ev.length > 0 ? lbl + " · " + ev.map(e => e.text || Words.tr("Timer")).join(", ") : lbl + " · " + Words.tr("Nothing scheduled");
                }
            }
            Pressable {
                id: addRem
                width: addRemLbl.implicitWidth + Style.space(16); height: Style.space(24); radius: height / 2
                accessibleName: Words.tr("Add reminder")
                color: pressed ? Theme.tint(Style.fillPressed) : hovered ? Theme.accentTint(0.24) : Theme.accentTint(0.14)
                onClicked: today.core.search("remind ")
                Label { id: addRemLbl; anchors.centerIn: parent; text: Words.tr("Add reminder"); font.pixelSize: Style.caption; color: Theme.accent }
            }
        }

        Rectangle { id: rule; width: parent.width; height: Style.hairline; color: Theme.tint(Style.lineHair) }

        // What is coming: timers counting down, with a line that shortens as they run, and reminders with their
        // moment. Three at most; a press opens the Palette on them, where each can be stopped or cancelled.
        Column {
            id: comingCol
            visible: today.coming.length > 0
            width: parent.width
            spacing: Style.space(4)
            Label { micro: true; text: Words.tr("Coming up") }
            Repeater {
                model: today.coming
                delegate: Pressable {
                    id: soon
                    required property var modelData
                    readonly property bool isTimer: modelData.kind === "timer"
                    readonly property string words: modelData.text !== "" ? modelData.text : Words.tr("Timer")
                    width: comingCol.width; height: Style.space(30)
                    radius: Style.rowRadius
                    accessibleName: words + ", " + (isTimer ? Words.tr("{time} left", { time: today.remaining(modelData.at) }) : today.moment(modelData.at))
                    onClicked: today.core.search(isTimer ? "timer" : "reminders")
                    Icon { id: soonIcon; x: Style.space(6); anchors.verticalCenter: parent.verticalCenter; name: soon.isTimer ? "clock" : "bell"; size: Style.iconSmall }
                    Label {
                        anchors { left: soonIcon.right; leftMargin: Style.space(10); right: soonWhen.left; rightMargin: Style.space(10); verticalCenter: parent.verticalCenter }
                        text: soon.words
                    }
                    Label {
                        id: soonWhen
                        anchors { right: parent.right; rightMargin: Style.space(8); verticalCenter: parent.verticalCenter }
                        text: soon.isTimer ? today.remaining(soon.modelData.at) : today.moment(soon.modelData.at)
                        color: soon.isTimer ? Theme.foreground : Theme.withAlpha(Theme.foreground, Style.textDim)
                        font.weight: soon.isTimer ? Font.DemiBold : Font.Medium
                    }
                    Rectangle {
                        visible: soon.isTimer
                        anchors { left: parent.left; bottom: parent.bottom; leftMargin: Style.space(6) }
                        height: Style.space(2); radius: height / 2
                        color: Theme.accentTint(0.5)
                        width: (parent.width - Style.space(12)) * Math.max(0, Math.min(1,
                               (soon.modelData.at - today.nowMs / 1000) / Math.max(1, soon.modelData.at - soon.modelData.made)))
                    }
                }
            }
        }

        // What your apps said, newest first, in the room that is left.
        Column {
            id: earlierCol
            readonly property bool none: (today.notices?.recent ?? []).length === 0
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
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    width: allRow.implicitWidth + Style.space(14); height: Style.space(22); radius: height / 2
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
                delegate: Item {
                    id: said
                    required property var modelData
                    width: column.width; height: today.earlierRow
                    readonly property string path: today.iconFor(modelData.icon)
                    Item {
                        id: mark
                        width: Style.space(26); height: width
                        anchors.verticalCenter: parent.verticalCenter
                        AppIcon { size: parent.width; source: said.path; name: said.modelData.app ?? ""; visible: said.path !== "" }
                        Icon { anchors.centerIn: parent; visible: said.path === ""; name: "bell"; size: Style.iconSmall }
                    }
                    Column {
                        anchors { left: mark.right; leftMargin: Style.space(12); right: parent.right; verticalCenter: parent.verticalCenter }
                        Label { width: parent.width; text: said.modelData.summary || said.modelData.app; font.weight: Font.DemiBold }
                        Label { width: parent.width; font.pixelSize: Style.caption; dim: Style.textDim
                            text: [said.modelData.app, today.when(said.modelData.at)].filter(s => s).join(" · ") }
                    }
                }
            }
        }
    }
}
