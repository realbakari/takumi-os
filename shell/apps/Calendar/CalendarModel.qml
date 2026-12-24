// What the Calendar window knows, all of it from `takumi calendar list` (lib/calendar.sh, docs/calendar.md): a
// month already laid out in weeks, each day with its number, its date written out and what is on it; the days
// ahead under their headings; the reminders; the calendars followed; and the words of every choice. Nothing
// about a date is worked out here. The window asks the commands to act and reads their last line: an event
// goes to `takumi calendar save` on its standard input, never in its arguments, and so does a sentence to
// `takumi calendar add`.
import QtQuick
import Quickshell
import Quickshell.Io
import "../Look"
import "../Look/Events.js" as Events

Scope {
    id: store

    property var month: null                 // { key, name, year, prev, next, pick, weekdays, weeks: [{ days: [...] }] }
    property var agenda: []                  // [{ date, heading, items }]
    property var reminders: []               // [{ id, kind, title, when, alert }]
    property var calendars: []               // [{ name, colour, from, here, fetched }]
    property var repeats: []                 // [{ value, label }]: the words of the Repeat choice
    property var alerts: []                  // and of the Alert choice
    property string todayLong: ""            // today, written out
    property string today: ""                // and as the command names it
    property string format: "24h"            // the clock's format
    // The week the chosen day is in: one of the month's own rows
    readonly property var week: month ? (month.weeks.find(w => w.days.some(d => d.date === chosen)) ?? null) : null
    // The weekday a week starts on (0 Sunday), read off the month the command laid out
    readonly property int firstDay: days.length > 0 ? store.at(days[0].date, 0).getDay() : 1
    property var full: ({})                  // a year's days, each with how many things are on it
    property string fullYear: ""             // the year that is
    property int fullThings: 0               // how many things the year holds,
    property int fullDays: 0                 // on how many days,
    property int fullMonth: -1               // and its fullest month (0 January), -1 when the year is empty
    property string problem: ""              // why your events or calendars cannot be read; then nothing is written
    property bool loaded: false              // the days have been read once: only then is a page drawn
    property bool readFailed: false          // the first reading failed: the page says so, with Try again
    property string readWhy: ""              // the reason the command gave, its first line
    property string asked: Quickshell.env("TAKUMI_CALENDAR_DAY") || "today"   // the month to read: a day in it, its key, or today
    property bool repick: true               // the month asked for is another one: its own day is chosen
    property string chosen: ""               // the day on show, as the command names it
    readonly property var days: month ? month.weeks.reduce((all, week) => all.concat(week.days), []) : []
    readonly property var day: days.find(d => d.date === chosen) ?? null
    property string busy: ""                 // the action running: save, remove, add, remind, cancel, person
    property string said: ""                 // what the last action said
    property string saidBy: ""               // and which action that was
    property bool failed: false              // and whether it failed
    signal finished(string what, bool ok, string id)

    // --- Finding: a year back and a year ahead, read once when you first type and again after a change; what you
    // type is matched in the title, the place, the note and the calendar's name, here, as you type. ---
    property string query: ""
    property var findAll: []
    property bool findRead: false
    property bool findStale: true
    readonly property var found: {
        const q = query.trim().toLocaleLowerCase();
        if (q === "") return [];
        const hit = findAll.filter(i => [i.title, i.place, i.note, i.calendar].some(w => (w || "").toLocaleLowerCase().includes(q)));
        // Past the most it shows, what is coming wins: a daily thing shows from today on, and the past fills what
        // room is left, nearest first.
        const coming = hit.filter(i => i.day >= today), gone = hit.filter(i => i.day < today);
        const room = Math.max(0, Sizes.findMost - coming.length);
        const kept = (room > 0 ? gone.slice(Math.max(0, gone.length - room)) : []).concat(coming.slice(0, Sizes.findMost));
        const by = {}, days = [];
        for (const i of kept) { if (!by[i.day]) { by[i.day] = []; days.push(i.day); } by[i.day].push(i); }
        return days.map(d => ({ date: d, items: by[d], past: d < today, heading: Words.date(new Date(d + "T12:00:00"), "dddd d MMMM yyyy") }));
    }
    readonly property int foundCount: { const q = query.trim().toLocaleLowerCase(); return q === "" ? 0 : findAll.filter(i => [i.title, i.place, i.note, i.calendar].some(w => (w || "").toLocaleLowerCase().includes(q))).length; }
    onQueryChanged: if (query.trim() !== "" && findStale && !finder.running) readFound()
    onFinished: { findStale = true; if (query.trim() !== "" && !finder.running) readFound(); }
    function readFound() {
        const at = today ? new Date(today + "T12:00:00") : new Date();
        const day = d => Qt.formatDate(d, "yyyy-MM-dd");
        const from = new Date(at), to = new Date(at);
        from.setFullYear(at.getFullYear() - 1); to.setFullYear(at.getFullYear() + 1);
        findStale = false;
        finder.command = ["takumi", "calendar", "list", "--from", day(from), "--to", day(to)];
        finder.running = true;
    }
    Process {
        id: finder
        onExited: if (store.findStale && store.query.trim() !== "") Qt.callLater(store.readFound)
        stdout: StdioCollector {
            onStreamFinished: {
                if (store.findStale) return;
                let v = null;
                try { v = JSON.parse(this.text); } catch (e) { v = null; }
                // Each thing by the day it falls on (a moved one on its new day); reminders, timers and birthdays have
                // no "on" of their own, so "on" alone would drop them.
                store.findAll = v && Array.isArray(v.items)
                    ? v.items.map(i => Object.assign({}, Events.thing(i, Words), { day: i.day || i.on || String(i.start || "").slice(0, 10) })).filter(i => i.day) : [];
                store.findRead = true;
            }
        }
    }

    // The command says days, months and what a thing is in English; the window says them in its own language: days
    // from their dates, the rest through Look/Events.js.
    function worded(v) {
        const at = day => new Date(day + "T12:00:00"), m = v.month;
        m.name = Words.locale.standaloneMonthName(at(m.key + "-01").getMonth(), Locale.LongFormat);
        m.weekdays = m.weeks[0].days.map(d => {
            const i = at(d.date).getDay();
            return { initial: Words.weekdayInitial(i), short: Words.locale.dayName(i, Locale.ShortFormat), name: Words.locale.dayName(i, Locale.LongFormat) };
        });
        for (const week of m.weeks) for (const d of week.days) {
            d.long = Words.date(at(d.date), "dddd d MMMM yyyy");
            d.typed = Events.typed(d.typed, Words);
            d.items = d.items.map(i => Events.thing(i, Words));
        }
        for (const r of v.reminders ?? []) r.when = Events.when(r.when, Words);
        for (const c of v.calendars ?? []) c.fetched = Events.when(c.fetched, Words);
        for (const list of [v.choices?.repeat, v.choices?.alert]) for (const o of list ?? []) o.label = Events.choice(o.label, Words);
        if (v.today) v.today_long = Words.date(at(v.today), "dddd d MMMM yyyy");
        for (const a of v.agenda ?? []) {
            a.items = (a.items ?? []).map(i => Events.thing(i, Words));
            a.heading = a.date === v.today ? Words.tr("Today") : a.date === shift(v.today, 1) ? Words.tr("Tomorrow")
                      : Words.date(at(a.date), a.date.slice(0, 4) === v.today.slice(0, 4) ? "dddd d MMMM" : "dddd d MMMM yyyy");
        }
        return v;
    }

    // --- Reading: an answer that is not a month never replaces one that was read. ---
    property bool again: false
    property string reading: ""              // what the reading under way was asked for
    Process {
        id: reader
        onExited: if (store.again) { store.again = false; Qt.callLater(store.read); }
        stderr: StdioCollector { id: readerErr; onStreamFinished: if (store.readFailed) store.readWhy = (this.text || "").trim().split("\n")[0] }
        command: ["takumi", "calendar", "list", "--month", store.asked, "--agenda", String(Sizes.agendaDays)]
        stdout: StdioCollector {
            onStreamFinished: {
                let v = null;
                try { v = JSON.parse(this.text); } catch (e) { v = null; }
                if (v && v.month && Array.isArray(v.month.weeks)) {
                    const here = v.month.weeks.some(week => week.days.some(d => d.date === store.chosen));
                    store.worded(v);
                    store.problem = v.problem ?? "";
                    store.todayLong = v.today_long ?? "";
                    store.today = v.today ?? "";
                    store.format = v.format ?? "24h";
                    // Read each minute: what is the same is left as it is, with the press or the keys that are on it.
                    for (const what of ["agenda", "reminders", "calendars"])
                        if (JSON.stringify(v[what] ?? []) !== JSON.stringify(store[what])) store[what] = v[what] ?? [];
                    store.repeats = v.choices ? v.choices.repeat ?? [] : [];
                    store.alerts = v.choices ? v.choices.alert ?? [] : [];
                    if (JSON.stringify(v.month) !== JSON.stringify(store.month)) store.month = v.month;
                    if (store.repick || !here) store.chosen = v.month.pick;
                    // Asked for another day meanwhile (an arrow held down): this month was on the way there
                    if (store.asked === store.reading) { store.repick = false; store.asked = v.month.key; }
                    store.loaded = true; store.readFailed = false;
                } else if (!store.loaded) { store.readFailed = true; store.readWhy = (readerErr.text || "").trim().split("\n")[0]; }
            }
        }
    }
    function read() { if (reader.running) again = true; else { reading = asked; reader.running = true; } }
    // The catalogue came after the first month did, or another language was picked: said again in it.
    Connections { target: Words; function onCodeChanged() { if (store.month) store.read(); } }
    // Another month, by the key the last one gave for it (prev, next), by a day in it, or the one today is in.
    function turn(to) { if (to) { asked = to; repick = true; read(); } }
    function previous() { if (month) turn(month.prev); }
    function next() { if (month) turn(month.next); }
    function toToday() { turn("today"); }
    // Dates are the command's own words (YYYY-MM-DD); these only step along them.
    function at(date, days) { const p = date.split("-").map(Number); return new Date(p[0], p[1] - 1, p[2] + days, 12); }
    // An hour as this computer's clock says it ("15:00" is "3:00 PM" on a twelve-hour one); the command reads either
    function hour(hm) {
        const p = /^(\d\d):(\d\d)$/.exec(hm || "");
        return p ? Style.formatTime(new Date(2026, 0, 1, Number(p[1]), Number(p[2]))) : hm || "";
    }
    function shift(date, days) {
        const d = at(date, days), two = n => (n < 10 ? "0" : "") + n;
        return d.getFullYear() + "-" + two(d.getMonth() + 1) + "-" + two(d.getDate());
    }
    function shiftYear(date, years) {
        const p = date.split("-");
        return (Number(p[0]) + years) + "-" + p[1] + "-" + (p[1] === "02" && p[2] === "29" ? "28" : p[2]);
    }

    // --- A year: how full each of its days is. Read when the year is on show, and again after a change. ---
    property string countYear: ""
    property bool countAgain: false
    Process {
        id: counter
        onExited: if (store.countAgain) { store.countAgain = false; Qt.callLater(store.count, store.countYear); }
        stdout: StdioCollector {
            onStreamFinished: {
                let v = null;
                try { v = JSON.parse(this.text); } catch (e) { v = null; }
                if (v && Array.isArray(v.items)) {
                    const year = counter.command[4].slice(0, 4), full = {}, months = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0];
                    let things = 0;
                    for (const item of v.items) {
                        if (item.source === "reminder" || item.source === "timer") continue;
                        const from = item.day, to = item.last_day ?? String(item.end || item.start).slice(0, 10);
                        const first = from < year + "-01-01" ? year + "-01-01" : from;
                        things++;
                        for (let day = first, n = 0; day <= to && day.slice(0, 4) === year && n < 366; day = store.shift(day, 1), n++) {
                            full[day] = (full[day] ?? 0) + 1;
                            if (day === from || day.slice(8) === "01") months[Number(day.slice(5, 7)) - 1]++;
                        }
                    }
                    const most = Math.max.apply(null, months);
                    store.full = full; store.fullYear = year; store.fullThings = things;
                    store.fullDays = Object.keys(full).length;
                    store.fullMonth = most > 0 ? months.indexOf(most) : -1;
                }
            }
        }
    }
    function count(year) {
        if (!/^[0-9]{4}$/.test(year)) return;
        countYear = year;
        if (counter.running) { countAgain = true; return; }
        counter.command = ["takumi", "calendar", "list", "--from", year + "-01-01", "--to", year + "-12-31"];
        counter.running = true;
    }
    function choose(date) { if (!repick && days.some(d => d.date === date)) chosen = date; else turn(date); }
    // Some days on from the day chosen, or from the one being read for; a month being read has no day yet.
    function walk(by) {
        const from = repick ? asked : chosen;
        if (/^\d{4}-\d\d-\d\d$/.test(from)) choose(shift(from, by));
    }

    // Today moves on at midnight and reminders ring: the days are read again now and then.
    Timer {
        interval: Sizes.poll
        repeat: true
        running: true
        onTriggered: store.read()
    }
    Timer { id: quiet; interval: Sizes.hush; onTriggered: if (!store.failed) store.said = "" }
    function hush() { if (busy === "") { said = ""; failed = false; } }

    // --- Doing: one action at a time. Its answer is read once it has exited and both its streams are closed.
    // What it is told goes to its input, which is then closed. ---
    property int runCode: -1
    property int runHeard: 0
    property string runInput: ""
    Process {
        id: runner
        stdinEnabled: true
        onStarted: {
            if (store.runInput !== "") runner.write(store.runInput);
            store.runInput = "";
            runner.stdinEnabled = false;
        }
        stdout: StdioCollector { id: runOut; onStreamFinished: { store.runHeard++; store.finish(); } }
        stderr: StdioCollector { id: runErr; onStreamFinished: { store.runHeard++; store.finish(); } }
        onExited: code => { runner.stdinEnabled = true; store.runCode = code; store.finish(); }
    }
    function run(what, argv, input) {
        if (busy !== "") return false;
        busy = what; runCode = -1; runHeard = 0;
        said = ""; failed = false; saidBy = what;
        runInput = input ?? "";
        runner.command = argv;
        runner.running = true;
        return true;
    }
    function finish() {
        if (runCode < 0 || runHeard < 2 || busy === "") return;
        const last = t => String(t ?? "").trim().split("\n").filter(s => s.trim() !== "").pop() ?? "";
        const what = busy, ok = runCode === 0, out = last(runOut.text), err = last(runErr.text);
        busy = "";
        // A kept event answers with its id; everything else with a sentence, and so does an event not kept.
        if (ok && what === "save") said = Words.tr("Kept in Calendar");
        else if (ok && what === "person") said = "";
        else if (ok) said = out;
        else said = out || err || Words.tr("That did not work");
        failed = !ok;
        quiet.restart();
        read();
        if (countYear !== "") count(countYear);
        finished(what, ok, ok && what === "save" ? out : "");
    }

    // An event as the form has it: { id, title, allday, day, last, from, to, repeat, until, alert, place, note };
    // no id for a new one. The command reads the day and the times as they are typed, and says what it cannot read.
    function save(event) { return run("save", ["takumi", "calendar", "save"], JSON.stringify(event) + "\n"); }
    function remove(id) { return run("remove", ["takumi", "calendar", "remove", id]); }
    function removeDay(id, on) { return run("remove", ["takumi", "calendar", "remove", id, "--this", on]); }
    // "Lunch with Ana Friday 1pm": the command finds the day and the time in it.
    function add(sentence) { return run("add", ["takumi", "calendar", "add"], sentence.trim() + "\n"); }
    // A reminder, as the Palette sends one: the words after takumi remind. The empty line answers its question
    // when there is no time in them, so it says what it wants instead of waiting.
    function remind(sentence) {
        const told = sentence.trim().split(" ").filter(w => w !== "");
        return told.length > 0 && run("remind", ["takumi", "remind"].concat(told), "\n");
    }
    function cancel(id) { return run("cancel", ["takumi", "remind", "cancel", id]); }
    function person(id) { return run("person", ["takumi", "people", "open", id]); }

    // When the window opens: each event's next alert is set (takumi calendar arm), and a followed calendar with
    // an address is fetched if its copy is a day old; then the days are read again.
    Process { id: armer; command: ["takumi", "calendar", "arm"]; onExited: store.read() }
    Process { id: fetcher; command: ["takumi", "calendar", "refresh", "--stale"]; onExited: store.read() }
    Component.onCompleted: { read(); armer.running = true; fetcher.running = true; }
}
