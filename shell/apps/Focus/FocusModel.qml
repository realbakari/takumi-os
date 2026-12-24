// Focus's state: the session as takumi focus state prints it, the week, the kinds, and what each action said. The
// commands do the work (lib/focus.sh); this reads their answers and asks them to act. See docs/focus.md.
import QtQuick
import Quickshell
import Quickshell.Io
import "../Look"

Scope {
    id: store

    property var session: ({ state: "none" })
    property var week: ({ days: [], total: 0, recent: [] })
    property var kinds: []
    property var apps: []                    // every app a kind can open, read when the editor first needs them
    property var themes: []
    property bool loaded: false              // the session has been read once: only then is a page drawn
    property bool readFailed: false          // the first reading failed: the page says so, with Try again
    property string readWhy: ""              // the reason the command gave, its first line
    property string busy: ""                 // the action running: start, pause, resume, end, note, draft, kind, remove
    property string said: ""                 // what the last action said, under its button
    property bool failed: false              // and whether it failed: then it is red
    property string draft: ""                // the assistant's line, waiting in the field for the person to keep it
    property string draftWhy: ""             // why there is none
    property real draftStarted: 0
    property real clock: Date.now() / 1000
    readonly property string mode: session.state ?? "none"
    readonly property real remaining: mode === "running" ? Math.max(0, (session.ends ?? 0) - clock)
                               : mode === "paused" ? (session.left ?? 0) : 0
    signal finished(string what, bool ok)

    // The time left is worked out here from when the session ends; the commands are asked only every few seconds.
    // While a session runs the clock ticks each second (only the last minute shows seconds); otherwise each half
    // minute, for "until 10:50" under Start.
    Timer {
        interval: store.mode === "running" ? 1000 : 30000
        repeat: true
        running: true
        onTriggered: store.clock = Date.now() / 1000
    }
    Timer {
        interval: Sizes.poll
        repeat: true
        running: true
        triggeredOnStart: true
        onTriggered: store.readState()
    }

    // --- Reading ---
    property bool stateAgain: false
    Process {
        id: stateReader
        stderr: StdioCollector { id: stateReaderErr; onStreamFinished: if (store.readFailed) store.readWhy = (this.text || "").trim().split("\n")[0] }
        command: ["takumi", "focus", "state"]
        stdout: StdioCollector {
            onStreamFinished: {
                let v = null;
                try { v = JSON.parse(this.text); } catch (e) { v = null; }
                if (v && v.state) {
                    const was = store.mode;
                    store.session = v;
                    store.clock = Date.now() / 1000;
                    if (!store.loaded) { store.loaded = true; store.readFailed = false; store.readWeek(); store.readKinds(); }
                    else if (was !== v.state) store.readWeek();
                    if (v.state !== "ended") { store.draft = ""; store.draftWhy = ""; }
                } else if (!store.loaded) { store.readFailed = true; store.readWhy = (stateReaderErr.text || "").trim().split("\n")[0]; }
                if (store.stateAgain) { store.stateAgain = false; store.readState(); }
            }
        }
    }
    function readState() { if (stateReader.running) stateAgain = true; else stateReader.running = true; }

    Process {
        id: weekReader
        command: ["takumi", "focus", "week"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { const v = JSON.parse(this.text); if (v && v.days) store.week = v; } catch (e) {}
            }
        }
    }
    function readWeek() { if (!weekReader.running) weekReader.running = true; }

    Process {
        id: kindReader
        command: ["takumi", "focus", "kind", "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { const v = JSON.parse(this.text); if (Array.isArray(v)) store.kinds = v; } catch (e) {}
            }
        }
    }
    function readKinds() { if (!kindReader.running) kindReader.running = true; }

    Process {
        id: appReader
        command: ["takumi", "focus", "kind", "apps"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { const v = JSON.parse(this.text); if (Array.isArray(v)) store.apps = v; } catch (e) {}
            }
        }
    }
    Process {
        id: themeReader
        command: ["takumi", "theme", "list"]
        stdout: StdioCollector { onStreamFinished: store.themes = this.text.split("\n").map(s => s.trim()).filter(s => s !== "") }
    }
    function readChoices() {
        if (apps.length === 0 && !appReader.running) appReader.running = true;
        if (themes.length === 0 && !themeReader.running) themeReader.running = true;
    }

    // --- Doing: one action at a time. Its answer is read once it has exited and both its streams are closed. ---
    property int runCode: -1
    property int runHeard: 0
    Process {
        id: runner
        stdout: StdioCollector { id: runOut; onStreamFinished: { store.runHeard++; store.finish(); } }
        stderr: StdioCollector { id: runErr; onStreamFinished: { store.runHeard++; store.finish(); } }
        onExited: code => { store.runCode = code; store.finish(); }
    }
    function run(what, argv) {
        if (busy !== "") return false;
        busy = what; runCode = -1; runHeard = 0;
        if (what !== "draft") { said = ""; failed = false; }
        runner.command = argv;
        runner.running = true;
        return true;
    }
    function finish() {
        if (runCode < 0 || runHeard < 2 || busy === "") return;
        const last = t => String(t ?? "").trim().split("\n").filter(s => s.trim() !== "").pop() ?? "";
        const what = busy, ok = runCode === 0, out = last(runOut.text), err = last(runErr.text);
        busy = "";
        if (what === "draft") {
            if (mode !== "ended" || draftStarted !== session.started) return;
            if (ok && out !== "") { draft = out; draftWhy = ""; }
            else draftWhy = err || out || Words.tr("The assistant could not write it");
        } else if (ok) {
            said = (what === "note" || what === "start") ? "" : out;
            failed = false;
        } else {
            said = out || err || Words.tr("That did not work");
            failed = true;
        }
        if (what === "kind" || what === "remove") readKinds();
        readState();
        readWeek();
        finished(what, ok);
    }

    function start(minutes, intention, kind) {
        const words = String(intention ?? "").trim().replace(/^-+\s*/, "");
        let argv = ["takumi", "focus", "start", String(minutes)];
        if (words !== "") argv.push(words);
        if (kind) argv = argv.concat(["--kind", kind]);
        return run("start", argv);
    }
    function pause() { return run("pause", ["takumi", "focus", "pause"]); }
    function resume() { return run("resume", ["takumi", "focus", "resume"]); }
    function end() { return run("end", ["takumi", "focus", "end"]); }
    function note(words) {
        const w = String(words ?? "").trim();
        return run("note", w === "" ? ["takumi", "focus", "note"] : ["takumi", "focus", "note", w]);
    }
    // What the last action said, forgotten when the page changes, so a failure stays where it happened.
    function forget() { if (busy === "") { said = ""; failed = false; } }
    function summarise() {
        if (busy !== "" || mode !== "ended") return false;
        draftStarted = session.started;
        draftWhy = "";
        draft = "";
        return run("draft", ["takumi", "focus", "draft"]);
    }
    // A kind: {name, minutes, apps: [{id, name}], theme, phase, dnd, allow: []}; was is its name before, to rename.
    function saveKind(k, was) {
        let argv = ["takumi", "focus", "kind", "save", "--name", k.name, "--minutes", String(k.minutes)];
        for (const a of k.apps) argv = argv.concat(["--app", a.id]);
        if (k.theme) argv = argv.concat(["--theme", k.theme]);
        if (k.phase) argv = argv.concat(["--phase", k.phase]);
        argv = argv.concat(["--dnd", k.dnd ? "on" : "off"]);
        for (const p of k.allow) argv = argv.concat(["--allow", p]);
        if (was) argv = argv.concat(["--was", was]);
        return run("kind", argv);
    }
    function removeKind(name) { return run("remove", ["takumi", "focus", "kind", "remove", name]); }

    // --- Words ---
    // A length as numbers and units, for Amount: 42 s, 24 min, 1 h, 1 h 20 min.
    function parts(secs) {
        const s = Math.max(0, Math.round(secs));
        if (s < 60) return [{ n: String(s), u: Words.tr("s") }];
        const m = Math.ceil(s / 60);
        if (m < 60) return [{ n: String(m), u: Words.tr("min") }];
        const h = Math.floor(m / 60), r = m % 60;
        const hours = { n: String(h), u: Words.tr("h") };
        return r === 0 ? [hours] : [hours, { n: String(r), u: Words.tr("min") }];
    }
    function minutesWords(m) { return parts(m * 60).map(p => p.n + " " + p.u).join(" "); }
    function hm(epoch) { return Style.formatTime(new Date(epoch * 1000)); }
    function names(list) {
        const l = list ?? [];
        return l.length <= 1 ? (l[0] ?? "") : Words.tr("{names} and {last}", { names: l.slice(0, -1).join(", "), last: l[l.length - 1] });
    }
    // Who gets through do not disturb, in a sentence.
    function through(allow) {
        const l = allow ?? [];
        return l.length === 0 ? Words.tr("urgent messages and alarms still come")
             : Words.n(l.length, "{names} still gets through, and alarms", "{names} still get through, and alarms", { names: names(l) });
    }
    // What starting does, in one line: until when nothing disturbs you, and who still can.
    function quietWords(time, allow) {
        const l = allow ?? [];
        return l.length === 0 ? Words.tr("Do not disturb until {time}, except urgent messages", { time: time })
             : Words.tr("Do not disturb until {time}, except {names}", { time: time, names: names(l) });
    }
    // The bar's sentence: the time left and until when nothing disturbs you, or this week at Start.
    function sentence() {
        if (!loaded) return "";
        if (mode === "running" || mode === "paused") {
            const left = parts(remaining).map(p => p.n + " " + p.u).join(" ");
            if (session.quiet) return Words.tr("Do not disturb until {time}", { time: hm(session.ends ?? 0) });
            if (mode === "paused") return Words.tr("Paused · {left} left", { left: left });
            return session.dnd ? Words.tr("{left} left · do not disturb until {time}", { left: left, time: hm(session.ends ?? 0) })
                               : Words.tr("{left} left · ends at {time}", { left: left, time: hm(session.ends ?? 0) });
        }
        if (mode === "ended") return Words.tr("{length} of focus", { length: minutesWords(Math.max(1, Math.round((session.focused ?? 0) / 60))) });
        if (!(week.total > 0)) return "";
        return Words.n(week.sessions ?? 0, "This week {length} · {n} session", "This week {length} · {n} sessions", { length: minutesWords(week.total) });
    }
    // A kind in one line: its length, what it opens, its look, who gets through.
    function kindWords(k) {
        const bits = [minutesWords(k.minutes)];
        if (k.apps && k.apps.length) bits.push(Words.tr("opens {apps}", { apps: names(k.apps.map(a => a.name)) }));
        const look = [k.phase ? Words.tr(k.phase.charAt(0).toUpperCase() + k.phase.slice(1)) : "", k.theme ?? ""].filter(s => s !== "" && s !== "Auto");
        if (look.length) bits.push(look.join(", "));
        bits.push(!k.dnd ? Words.tr("messages as usual") : k.allow && k.allow.length ? Words.tr("quiet but {names}", { names: names(k.allow) }) : Words.tr("do not disturb"));
        return bits.join(" · ");
    }
}
