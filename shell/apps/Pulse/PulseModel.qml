// What Pulse knows: a reading of this computer every two seconds from `takumi pulse watch` (lib/pulse.sh), the
// last two minutes of them kept for the band, and which program is chosen. Nothing is kept once the window
// closes. Asking a program to quit and ending one are each one `takumi pulse quit`, whose last line is kept to be
// said under the buttons; a program asked to quit and still there five seconds later is said in amber, since what
// comes next waits on you. See docs/pulse.md.
import QtQuick
import Quickshell
import Quickshell.Io
import "../Look"

Item {
    id: store
    visible: false

    property bool loaded: false
    property bool failed: false            // the reader ended: no /proc, or no jq
    property string failedWhy: ""          // its own last word on stderr
    property string lastAt: ""             // when the last reading came, for a reader that ended later
    property var now: null                 // the latest reading
    property var past: []                  // the readings kept, oldest first: { cpu, by: { id: cpu } }
    property var titles: ({})              // id -> name, for every program seen while the window is open
    property int beat: 0                   // counts readings: the band repaints on it
    property int chosenId: -1
    property bool byMemory: false
    // What the last quit said, for the program it was about (by id), and how: "" plain, "late" it has not quit (amber),
    // "failed" the command refused (red).
    property string said: ""
    property int saidFor: -1
    property string saidHow: ""
    property var asked: null               // { id, startTicks, name }: asked to quit, looked for again after a while
    // Your programs at the first reading, "id:startTicks" -> name; what started and quit since is said against it.
    property var opened: null
    readonly property var changed: {
        beat;
        if (!opened || !now || !Array.isArray(now.mine)) return { started: [], quit: [] };
        const here = {};
        for (const m of now.mine) here[m[0] + ":" + m[1]] = m[2];
        const names = list => list.filter((n, i) => list.indexOf(n) === i);
        return { started: names(Object.keys(here).filter(k => !(k in opened)).map(k => here[k])),
                 quit: names(Object.keys(opened).filter(k => !(k in here)).map(k => opened[k])) };
    }
    readonly property var programs: !now ? [] : byMemory ? now.programs.slice().sort((a, b) => b.memory - a.memory || b.cpu - a.cpu || a.id - b.id) : now.programs
    // Finding a program by name, among the ones read (the busiest 60): the list, the arrows and the count follow.
    property string query: ""
    readonly property var found: {
        const q = query.trim().toLocaleLowerCase();
        return q === "" ? programs : programs.filter(p => (p.name || "").toLocaleLowerCase().includes(q));
    }
    readonly property var chosen: programs.find(p => p.id === chosenId) ?? null
    onQueryChanged: if (chosen && !found.includes(chosen)) chosenId = -1

    // The programs the band names: the ones that took the most of the last two minutes, the busiest first.
    readonly property var named: {
        beat;
        const sum = {};
        for (const r of past) for (const id in r.by) sum[id] = (sum[id] ?? 0) + r.by[id];
        return Object.keys(sum).filter(id => sum[id] > 0).sort((a, b) => sum[b] - sum[a]).slice(0, Sizes.ribbons).map(id => Number(id));
    }
    // The band's full height: the smallest step that holds the busiest moment kept.
    readonly property int ceiling: {
        beat;
        let m = 0;
        for (const r of past) if (r.cpu > m) m = r.cpu;
        for (const s of Sizes.steps) if (m <= s) return s;
        return 100;
    }

    function size(b) {
        if (b >= 1073741824) return Words.tr("{n} GB", { n: Words.figure(b / 1073741824, b < 10737418240 ? 1 : 0) });
        if (b >= 1048576) return Words.tr("{n} MB", { n: Math.round(b / 1048576) });
        return Words.tr("{n} KB", { n: Math.round(b / 1024) });
    }
    function share(v) { return Words.percent(v, v >= 10 ? 0 : 1); }
    function since(at) {
        if (!now) return "";
        const s = Math.max(0, now.at - at), m = Math.floor(s / 60), h = Math.floor(m / 60), d = Math.floor(h / 24);
        if (d > 0) return Words.n(d, "started {n} day ago", "started {n} days ago");
        if (h > 0) return Words.n(h, "started {n} hour ago", "started {n} hours ago");
        if (m > 0) return Words.n(m, "started {n} minute ago", "started {n} minutes ago");
        return Words.tr("started just now");
    }
    function step(by) {
        const list = found;
        if (list.length === 0) return;
        const at = list.findIndex(p => p.id === chosenId);
        chosenId = list[Math.max(0, Math.min(list.length - 1, at < 0 ? 0 : at + by))].id;
    }
    function send(argv) { quitter.command = argv; quitter.running = true; }
    function quit(id, force) {
        if (failed || quitter.running || !chosen || chosen.id !== id || chosen.kind !== "mine" || !Number.isInteger(chosen.startTicks)) return;
        patience.stop();
        asked = force ? null : { id: id, startTicks: chosen.startTicks, name: chosen.name };
        said = ""; saidFor = id; saidHow = "";
        send(["takumi", "pulse", "quit", String(id), "--start-ticks=" + chosen.startTicks].concat(force ? ["--force"] : []));
    }
    // The command's last line, from what it printed or, when it refused, from its complaint.
    function heard(code, out, err) {
        const last = t => (t || "").split("\n").filter(l => l.trim() !== "").pop() ?? "";
        said = code === 0 ? last(out) : (last(err) || last(out));
        saidHow = code === 0 ? "" : "failed";
        if (code !== 0) asked = null;
    }
    // Five seconds after asking: still there, with the same start, it did not quit.
    function lookAgain() {
        const a = asked;
        asked = null;
        if (!a || !now || !now.programs.some(p => p.id === a.id && p.startTicks === a.startTicks)) return;
        said = Words.tr("{name} has not quit. Hold to end it now ends it; what it had not saved is lost.", { name: a.name });
        saidFor = a.id;
        saidHow = "late";
    }
    // Keep process identity and the command's raw names intact. Only the window uses these labels.
    function displayProgram(p) {
        if (p.kind === "kernel") return Object.assign({}, p, { name: Words.tr("System") });
        if (p.kind !== "desktop") return p;
        if (p.name === "niri") return Object.assign({}, p, { name: Words.tr("Window manager") });
        if (p.name === "Takumi") return Object.assign({}, p, { name: Words.tr("Desktop shell") });
        return p;
    }
    function take(j) {
        if (!j || !Array.isArray(j.programs)) return;
        j = Object.assign({}, j, { programs: j.programs.map(displayProgram) });
        if (chosen && !j.programs.some(p => p.id === chosen.id && p.startTicks === chosen.startTicks && p.kind === chosen.kind)) chosenId = -1;
        const by = {};
        for (const p of j.programs) { if (p.cpu > 0) by[p.id] = p.cpu; titles[p.id] = p.name; }
        // The first two readings include the cost of opening Pulse itself.
        if (beat >= 2) past.push({ cpu: j.cpu, by: by });
        if (past.length > Sizes.kept) past.shift();
        if (!opened && Array.isArray(j.mine)) {
            const o = {};
            for (const m of j.mine) o[m[0] + ":" + m[1]] = m[2];
            opened = o;
        }
        now = j;
        loaded = true;
        beat++;
    }

    Process {
        id: quitter
        stdout: StdioCollector { id: quitOut }
        stderr: StdioCollector { id: quitErr }
        onExited: code => { store.heard(code, quitOut.text, quitErr.text); if (store.asked) patience.restart(); }
    }
    Timer { id: patience; interval: Sizes.patience; onTriggered: store.lookAgain() }

    Process {
        id: watch
        command: ["takumi", "pulse", "watch"]
        running: true
        stdout: SplitParser {
            onRead: line => {
                let j = null;
                try { j = JSON.parse(line); } catch (e) { return; }
                store.take(j);
            }
        }
        stderr: SplitParser { onRead: line => { if (line.trim()) store.failedWhy = line.trim(); } }
        onStarted: { store.failed = false; store.failedWhy = ""; }
        onExited: { store.failed = true; store.lastAt = Style.formatTime(new Date()); }
    }
    // Apps that rest when memory runs short (takumi pulse lean): { choice, on, apps: [{ name, was, now }] }.
    property var lean: null
    readonly property var resting: lean && lean.on && Array.isArray(lean.apps) ? lean.apps : []
    readonly property real restingLess: resting.reduce((sum, a) => sum + Math.max(0, a.was - a.now), 0)
    property string leanFailed: ""
    function setLean(on) { if (leanSet.running) return; leanFailed = ""; leanSet.command = ["takumi", "pulse", "lean", on ? "on" : "off"]; leanSet.running = true; }
    Process {
        id: leanRead
        command: ["takumi", "pulse", "lean", "status", "--json"]
        running: true
        stdout: StdioCollector { onStreamFinished: { try { store.lean = JSON.parse(text); } catch (e) {} } }
    }
    Process {
        id: leanSet
        stderr: StdioCollector { id: leanErr }
        onExited: code => { if (code !== 0) store.leanFailed = leanErr.text.trim().split("\n").pop(); leanRead.running = true; }
    }
    Timer { interval: Sizes.leanEvery; repeat: true; running: true; onTriggered: if (!leanSet.running) leanRead.running = true }
    // Try again: the reader started anew; what it read before stays on screen until the first new reading.
    function readAgain() { if (!watch.running) watch.running = true; }
}
