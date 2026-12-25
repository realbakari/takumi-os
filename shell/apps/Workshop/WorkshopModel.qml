// What the Workshop knows: takumi workshop watch (lib/workshop/watch.py) says what every agent does as it does it, and
// this keeps it: the agents, each one's record, the projects as worlds, what is outside them. It also runs what the
// window's few buttons ask for, one takumi command each, and keeps the last word of it. See docs/workshop.md.
import QtQuick
import Quickshell
import Quickshell.Io
import "../Look"
import "Read.js" as Read

Scope {
    id: store

    property var agents: []                  // {s, agent, name, dir, root, state, since, changed, window, plan, over, stopped, hears}
    property var usage: ({})                 // separate from the cards so a sample never reorders them
    function resources(agent) {
        const u = agent && !past && !agent.over ? usage[agent.s] : null;
        if (!u) return "";
        return [u.cpu === null ? "" : Words.tr("Processor") + " " + Words.percent(u.cpu), size(u.memory)].filter(Boolean).join(" · ");
    }
    property var records: ({})               // session -> its events, oldest first; "" for changes nobody is known to have made
    property var worlds: ({})                // project folder -> {name, land, files}
    property var outside: []                 // {id, s, how, kind, name, path, size, port, used…}
    property int beat: 0                     // goes up with every change to records: what reads them reads it
    property bool loaded: false
    property bool failed: false
    property string failedWhy: ""
    property real clock: Date.now() / 1000
    property real view: 0                    // a moment gone back to, in seconds; 0 is now
    readonly property bool past: view > 0
    readonly property real t: past ? view : clock
    readonly property bool stopped: agents.some(a => a.stopped && !a.over)
    property var kin: []                     // agents on this computer and whether they are connected: {agent, name, state}
    property var gone: ({})                  // what was just cleared, and when: it falls

    Timer { interval: Sizes.second; repeat: true; running: true; onTriggered: store.clock = Date.now() / 1000 }

    function events(s) { return records[s] ?? []; }
    // Read once a change, not once a binding.
    readonly property var kept: ({ at: "", know: {} })       // changed in place: nothing waits on it
    function know(s) {
        const now = beat + ":" + (past ? view : "now");
        if (kept.at !== now) { kept.at = now; kept.know = {}; }
        return kept.know[s] ?? (kept.know[s] = Read.know(events(s), past ? view : Infinity));
    }
    function agent(s) { return agents.find(a => a.s === s) ?? null; }
    function state(a) { return Read.state(a, know(a.s), past); }

    function hear(line) {
        let v = null;
        try { v = JSON.parse(line); } catch (e) { return; }
        if (v.k === "agents") { agents = v.list; }
        else if (v.k === "usage") usage = v.bySession;
        else if (v.k === "ev") { (records[v.s] ?? (records[v.s] = [])).push(...v.e); records[v.s].sort((a, b) => a.t - b.t); beat++; }
        else if (v.k === "again") { records[v.s] = []; beat++; }
        else if (v.k === "world") { worlds = Object.assign({}, worlds, { [v.root]: { name: v.name, land: v.land, files: v.files } }); }
        else if (v.k === "out") {
            const here = {};
            for (const o of v.list) here[o.id] = true;
            const falls = Object.assign({}, gone);
            for (const o of outside) if (o.kind === "temp" && !here[o.id]) falls[o.id] = falls[o.id] ?? { thing: o, at: Date.now() };
            for (const id in falls) if (here[id]) delete falls[id];
            gone = falls; outside = v.list;
            if (Object.keys(falls).length) fallen.restart();
        } else if (v.k === "now") loaded = true;
    }
    Timer { id: fallen; interval: Sizes.fall; onTriggered: store.gone = ({}) }      // and then the others close up
    Process {
        id: watch
        command: ["takumi", "workshop", "watch"]
        running: true
        stdout: SplitParser { onRead: line => store.hear(line) }
        stderr: SplitParser { onRead: line => { if (line.trim()) store.failedWhy = line.trim(); } }
        onStarted: { store.failed = false; store.failedWhy = ""; }
        onExited: store.lostWatch()
    }
    function lostWatch() {
        // Do not offer actions against stale processes or files while retrying.
        failed = true; loaded = false;
        agents = []; outside = []; gone = ({}); worlds = ({}); usage = ({});
        records = ({}); beat++;
        view = 0; askMoment("");
    }
    function again() { if (!watch.running) watch.running = true; }

    // Which of the tools here say what they do.
    // Launchers and hook support are independent. OpenCode can launch without
    // hooks, and Gemini can report without having a Takumi launcher.
    property var launchers: []
    Process {
        command: ["takumi", "agent", "open", "--list"]
        running: true
        stdout: StdioCollector { onStreamFinished: {
            store.launchers = this.text.trim().split("\n").map(l => l.split("\t"))
                .filter(p => p[2] === "yes").map(p => ({agent: p[0], name: p[1]}));
        } }
    }
    Process {
        id: kinRead
        command: ["takumi", "agent", "connect", "--list"]
        running: true
        stdout: StdioCollector { onStreamFinished: store.kin = this.text.split("\n").filter(l => l !== "").map(l => { const p = l.split("\t"); return { agent: p[0], name: p[1], state: p[2] }; }) }
    }

    // What is left of each agent's own limits (takumi agent limits), read again twice a minute: the pace moves with the clock.
    property var limits: []
    Process {
        id: limitsRead
        command: ["takumi", "agent", "limits", "--json"]
        stdout: StdioCollector { onStreamFinished: { try { store.limits = this.text.split("\n").filter(l => l !== "").map(l => JSON.parse(l)); } catch (e) { store.limits = []; } } }
    }
    Timer { interval: Sizes.limitsEvery; repeat: true; triggeredOnStart: true; running: true; onTriggered: if (!limitsRead.running) limitsRead.running = true }

    // --- What a button asks for: one command, its last word, and how it goes back ---
    property string said: ""
    property bool saidBad: false
    property var way: null                   // the command that takes it back, while its word shows
    property string busy: ""                 // what is running, so a button is not pressed twice
    property var wait: []
    function run(what, argv, back) { wait = wait.concat([{ what: what, argv: argv, back: back ?? null }]); next(); }
    function next() {
        if (doer.running || wait.length === 0) return;
        const one = wait[0]; wait = wait.slice(1);
        busy = one.what; doer.back = one.back;
        doer.command = one.argv; doer.running = true;
    }
    Process {
        id: doer
        property var back: null
        property string undone: ""
        stdinEnabled: true
        stdout: StdioCollector { id: doerOut }
        stderr: StdioCollector { id: doerErr }
        onStarted: { write("yes\n"); stdinEnabled = false; }       // the press was the yes: the window said what it does
        onExited: code => {
            stdinEnabled = true;
            const last = t => (t || "").split("\n").filter(l => l.trim() !== "").pop() ?? "";
            store.saidBad = code !== 0;
            store.said = code === 0 ? last(doerOut.text) : last(doerErr.text) || last(doerOut.text);
            store.way = code === 0 && back ? back(doerOut.text) : null;
            store.busy = ""; quiet.restart(); kinRead.running = true;
            store.next();
        }
    }
    Timer { id: quiet; interval: Sizes.hush; onTriggered: { store.said = ""; store.way = null; } }

    // What a command changed says how it goes back: the last word of its undo line (docs/undo.md), a name or a kept copy.
    // For back the snapshot id precedes the quoted project path. "1" changes
    // meaning as soon as another agent writes a snapshot in that folder.
    readonly property string withWay: 'f=$(mktemp) || exit 1; TAKUMI_UNDO_FILE="$f" takumi agent "$@"; rc=$?; if [ "$1" = back ]; then awk \'NR==1 && $3=="back" {print "takumi-back", $4}\' "$f"; else sed -n "1s/^takumi agent .* /takumi-back /p" "$f"; fi; rm -f "$f"; exit $rc'
    function clear(things) {
        const paths = things.filter(o => !o.used).map(o => o.path);
        if (paths.length) run("clear", ["sh", "-c", withWay, "_", "clear"].concat(paths), t => { const to = wayIn(t); return to ? ["takumi", "agent", "clear", "--back", to] : null; });
    }
    function wayIn(text) {
        const m = text.match(/^takumi-back ([\w.\/-]+)$/m);        // a name with more than that in it gets no button; Super+Z has it
        said = text.split("\n").filter(l => l.trim() !== "" && !l.startsWith("takumi-back ")).join(" ");
        return m ? m[1] : "";
    }
    function quit(thing) { run("quit", ["takumi", "pulse", "quit", String(thing.pid), "--only", "--start-ticks=" + thing.start]); }
    function restore(thing) { run("restore", ["sh", "-c", withWay, "_", "restore", thing.path], t => { const to = wayIn(t); return to ? ["takumi", "agent", "restore", thing.path, to] : null; }); }
    function stopAll() { run("stop", ["takumi", "agent", stopped ? "go" : "stop"]); }
    function connect(kind) { run("connect", ["takumi", "agent", "connect", kind], () => ["takumi", "agent", "disconnect", kind]); }
    function open(kind) { Quickshell.execDetached(["takumi", "agent", "open", kind]); }
    function goTo(a) { if (a.window) Quickshell.execDetached(["takumi", "agent", "show", String(a.pid || 0), String(a.window)]); }
    // What it changed since its last turn began, new files too, in a terminal; with nothing to read the window says so.
    function review(a) { run("review", ["sh", "-c", 'if takumi agent review --any "$1"; then takumi terminal open --dir "$1" -- takumi agent review </dev/null >/dev/null 2>&1 & else echo "$2"; fi', "_", Read.home(a, know(a.s)), Words.tr("Nothing to review: the files are as they were when its turn began")]); }
    function undoLast() { if (way) run("undo", way); }

    // Going back: which snapshot stands for the moment looked at, and how many files it changes.
    property var moment: null                // {root, id, t, files}
    // Nothing changed there between that snapshot and the moment looked at. Otherwise (a change no agent reported, a
    // snapshot that could not be made) the button says the time it really goes back to.
    readonly property bool momentIsHere: {
        if (!moment) return true;
        for (const s in records) for (const e of records[s]) if (e.k === "file" && e.root === moment.root && e.t > moment.t + 1 && e.t <= view) return false;
        return true;
    }
    property string momentFor: ""
    function askMoment(root) {
        const key = past && root ? root + ":" + Math.floor(view) : "";
        if (key === momentFor) return;
        momentFor = key; moment = null;
        if (key !== "") momentSoon.restart();
    }
    Timer { id: momentSoon; interval: 250; onTriggered: store.readMoment() }
    function readMoment() {
        // Never relabel an in-flight result when the user scrubs into a different project.
        if (momentFor === "" || momentRead.running || moment) return;
        const at = momentFor.lastIndexOf(":");
        momentRead.key = momentFor;
        momentRead.command = ["takumi", "agent", "back", "--at", String(Number(momentFor.slice(at + 1)) + 1), "--look", momentFor.slice(0, at)];
        momentRead.running = true;
    }
    function finishMoment(key, code, text) {
        if (key !== momentFor) { if (!momentSoon.running) Qt.callLater(readMoment); return; }
        if (code !== 0 || !past || !key) return;
        const p = text.trim().split("\t");
        if (p.length === 3 && /^[a-f0-9]{40}$/.test(p[0]) && /^\d+$/.test(p[1]) && /^[1-9]\d*$/.test(p[2]))
            moment = { root: key.slice(0, key.lastIndexOf(":")), id: p[0], t: Number(p[1]), files: Number(p[2]) };
    }
    Process {
        id: momentRead
        property string key: ""
        stdout: StdioCollector { id: momentOut }
        onExited: code => store.finishMoment(key, code, momentOut.text)
    }
    function putBack() {
        if (!past || !moment || busy !== "") return;
        const m = moment;
        view = 0;
        run("back", ["sh", "-c", withWay, "_", "back", m.id, m.root], t => {
            const id = wayIn(t);
            return /^[a-f0-9]{40}$/.test(id) ? ["takumi", "agent", "back", id, m.root] : null;
        });
    }

    function size(b) { return Words.size(b); }
    function ago(s) {
        if (s < 5) return Words.tr("now");
        if (s < 60) return Words.tr("{n} s ago", { n: Math.round(s) });
        if (s < 3600) return Words.tr("{n} min ago", { n: Math.round(s / 60) });
        return Words.tr("{n} h ago", { n: Math.round(s / 3600) });
    }
    function when(t) { return Style.formatTime(new Date(t * 1000)); }
}
