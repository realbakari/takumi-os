// People's state: the list as takumi people list prints it, the window's own clock for the time where each
// person is, and what the last action said. The commands do the work (lib/people.sh); this reads their answers
// and asks them to act. A person's details go to a command on its input, never in its arguments. See
// docs/people.md.
import QtQuick
import Quickshell
import Quickshell.Io
import "../Look"
import "Find.js" as Find

Scope {
    id: store

    property var people: []                  // each as the command gives it, and hay: what it is found by
    property string format: ""               // 12h or 24h, the clock's
    property int here: 0                     // this computer's seconds east of UTC
    property string problem: ""              // why the file cannot be read; then nobody is listed
    property bool loaded: false              // the list has been read once: only then is a page drawn
    property bool readFailed: false          // the first reading failed: the page says so, with Try again
    property string readWhy: ""              // the reason the command gave, its first line
    property string busy: ""                 // the action running: save, remove, pin, export, exportAll, import, email, copy, photo
    property string said: ""                 // what the last action said
    property string saidBy: ""               // and which action that was
    property bool failed: false              // and whether it failed: then it is red
    property real clock: Date.now() / 1000
    readonly property bool twelve: format === "12h"
    signal finished(string what, bool ok, string id)

    Timer {
        interval: Sizes.tick
        repeat: true
        running: true
        onTriggered: store.clock = Date.now() / 1000
    }
    // Offsets change with summer time and birthdays with the date, so the list is read again now and then.
    Timer {
        interval: Sizes.poll
        repeat: true
        running: true
        triggeredOnStart: true
        onTriggered: store.read()
    }

    // --- Reading: an answer that is not the list never replaces a list that was read. ---
    property bool again: false
    Process {
        id: reader
        onExited: if (store.again) { store.again = false; Qt.callLater(store.read); }
        stderr: StdioCollector { id: readerErr; onStreamFinished: if (store.readFailed) store.readWhy = (this.text || "").trim().split("\n")[0] }
        command: ["takumi", "people", "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                let v = null;
                try { v = JSON.parse(this.text); } catch (e) { v = null; }
                if (v && Array.isArray(v.people)) {
                    for (const p of v.people) p.hay = Find.hay(p);
                    store.problem = v.problem ?? "";
                    store.format = v.format ?? "";
                    store.here = v.offset ?? 0;
                    if (JSON.stringify(store.people) !== JSON.stringify(v.people)) store.people = v.people;
                    store.clock = Date.now() / 1000;
                    store.loaded = true; store.readFailed = false;
                } else if (!store.loaded) { store.readFailed = true; store.readWhy = (readerErr.text || "").trim().split("\n")[0]; }
            }
        }
    }
    function read() { if (reader.running) again = true; else reader.running = true; }

    // --- Doing: one action at a time. Its answer is read once it has exited and both its streams are closed.
    // What it needs to know of a person is written to its input, which is then closed. ---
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
        const what = busy, out = last(runOut.text), err = last(runErr.text);
        let ok = runCode === 0;
        let id = "";
        busy = "";
        if (ok && what === "save") {
            let v = null;
            try { v = JSON.parse(out); } catch (e) { v = null; }
            ok = typeof v?.id === "string" && v.id !== "";
            id = ok ? v.id : "";
            said = ok ? (v.said ?? "") : Words.tr("That did not work");
        } else if (ok) {
            if (what === "remove") id = runner.command[3];
            said = out;
        } else said = err || out || Words.tr("That did not work");
        failed = !ok;
        read();
        finished(what, ok, id);
    }

    // A person: {id, name, role, email, phone, handle, city, birthday, group, notes}; no id for someone new.
    function save(person) { return run("save", ["takumi", "people", "save", "--json"], JSON.stringify(person) + "\n"); }
    function remove(id) { return run("remove", ["takumi", "people", "remove", id]); }
    function pin(id, on) { return run("pin", ["takumi", "people", "pin", id, on ? "on" : "off"]); }
    function exportOne(id) { return run("export", ["takumi", "people", "export", id]); }
    function exportAll() { return run("exportAll", ["takumi", "people", "export"]); }
    function importFile() { return run("import", ["takumi", "people", "import"]); }
    function email(id) { return run("email", ["takumi", "people", "email", id]); }
    function copy(id, what) { return run("copy", ["takumi", "people", "copy", id, what]); }
    // A photo: the command opens the chooser and keeps a copy of the picture chosen; the list then names it.
    function photo(id) { return run("photo", ["takumi", "people", "photo", id]); }
    function photoOff(id) { return run("photo", ["takumi", "people", "photo", id, "--remove"]); }

    // --- Words ---
    // The time where a person is, "" when their city gives none.
    function timeThere(p) {
        return p && p.offset !== null && p.offset !== undefined ? Find.timeAt(clock, p.offset, twelve) : "";
    }
    // Where that time is: "Tokyo · +9 h · tomorrow there".
    function placeWords(p) {
        if (!p || p.offset === null || p.offset === undefined) return "";
        const bits = [p.city || p.zone, p.diff], shift = Find.dayShift(clock, p.offset, here);
        if (shift > 0) bits.push(Words.tr("tomorrow there"));
        if (shift < 0) bits.push(Words.tr("yesterday there"));
        return bits.filter(b => b !== "").join(" · ");
    }
    // A birthday as a date in the person's language: "14 March 1990", or "14 March" without the year.
    function dateWords(born) {
        if (!born) return "";
        const d = new Date(born.year ?? 2000, born.month - 1, born.day);
        if (born.year !== null && born.year !== undefined) d.setFullYear(born.year);
        return Words.date(d, born.year ? "d MMMM yyyy" : "d MMMM");
    }
    function untilWords(days) {
        return days === 0 ? Words.tr("today") : days === 1 ? Words.tr("tomorrow") : Words.n(days, "in {n} day", "in {n} days");
    }
    // A person's birthday in a line: "14 March 1990 · turns 37 in 95 days", "14 March · tomorrow". What is kept
    // but is not a date is shown as it is.
    function birthdayWords(p) {
        if (!p) return "";
        if (!p.born) return p.birthday ?? "";
        const when = untilWords(p.born.in);
        return dateWords(p.born) + " · " + (p.born.turns ? Words.tr("turns {age} {when}", { age: p.born.turns, when: when }) : when);
    }
    // For the list, and only within a week: "Birthday today", "Birthday in 3 days".
    function birthdaySoon(p) {
        if (!p || !p.born || p.born.in > Sizes.soon) return "";
        return Words.tr("Birthday {when}", { when: untilWords(p.born.in) });
    }
}
