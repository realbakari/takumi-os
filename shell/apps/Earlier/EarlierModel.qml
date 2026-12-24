// Earlier's state: the day on show (takumi earlier day), the moment chosen and where the scale's line stands, and
// what each action did. The commands do the work (lib/earlier.sh); this reads their answers and asks them to act.
// See docs/earlier.md.
import QtQuick
import Quickshell
import Quickshell.Io
import "../Look"

Scope {
    id: store

    property string day: ""                  // YYYY-MM-DD; empty is today
    property var info: ({})                  // the day's words, the days around it, where each source stands
    property var moments: []                 // every moment of the day, in order of time
    property bool loaded: false              // the first day has been read: only then can it be empty
    property bool readFailed: false
    property string readWhy: ""              // the reason the command gave, its first line
    property string filter: "all"            // all, changes, files, copies, messages, apps
    property string query: ""
    property var shown: []                   // the moments the filter and the search leave, each with its hour heading
    property int selected: -1                // an index into shown
    property int action: 0                   // the chosen moment's action that Enter presses (Tab moves it)
    property real playhead: 0                // where the scale's line stands, an epoch: the chosen moment, or the pointer
    property real target: 0                  // a moment asked for before its day was read
    property var outcome: ({})               // a moment's key → {state: working|done|failed|waits, words, saved}
    property string busy: ""                 // the key of the moment whose action runs; one at a time
    property bool indexing: false

    readonly property var current: selected >= 0 && selected < shown.length ? shown[selected] : null
    readonly property var filters: [
        { id: "all",      label: "Everything", kinds: [] },  // words: said through Words where it is shown
        { id: "changes",  label: "Changes",    kinds: ["you", "change", "hands", "agent"] },  // words: said through Words where it is shown
        { id: "files",    label: "Files",      kinds: ["version", "file"] },  // words: said through Words where it is shown
        { id: "copies",   label: "Copied",     kinds: ["copy"] },  // words: said through Words where it is shown
        { id: "messages", label: "Messages",   kinds: ["notice"] },  // words: said through Words where it is shown
        { id: "apps",     label: "Apps",       kinds: ["app"] }  // words: said through Words where it is shown
    ]
    readonly property var counts: {
        const c = {};
        for (const f of filters) c[f.id] = moments.filter(m => f.kinds.length === 0 || f.kinds.includes(m.kind)).length;
        return c;
    }
    // When the computer was in use: the apps' spans, whatever the filter, for the scale's quiet band.
    readonly property var spans: moments.filter(m => m.kind === "app")

    function keyOf(m) { return m ? m.kind + ":" + m.t + ":" + m.title : ""; }
    function ymd(epoch) {
        const d = new Date(epoch * 1000);
        const pad = n => (n < 10 ? "0" : "") + n;
        return d.getFullYear() + "-" + pad(d.getMonth() + 1) + "-" + pad(d.getDate());
    }

    // --- Reading a day ---
    property bool again: false
    Process {
        id: reader
        stderr: StdioCollector { id: readerErr }
        stdout: StdioCollector { id: readerOut }
        onExited: code => store.readDay(code, readerOut.text, readerErr.text)
    }
    function readDay(code, text, error) {
        // A newer request owns the target. Never show an older day's actions for it.
        if (again) { again = false; load(); return; }
        let v = null;
        try { v = JSON.parse(text); } catch (e) {}
        if (code === 0 && v && Array.isArray(v.moments)) {
            readFailed = false;
            take(v);
            return;
        }
        readFailed = true;
        readWhy = (error || "").trim().split("\n")[0];
        loaded = false;
        moments = []; shown = []; info = {}; selected = -1;
    }
    function load() {
        if (reader.running) { again = true; return; }
        reader.command = day === "" ? ["takumi", "earlier", "day"] : ["takumi", "earlier", "day", day];
        reader.running = true;
    }
    function take(v) {
        const keep = keyOf(current);
        info = v;
        moments = v.moments;
        loaded = true;
        const requested = target;
        target = 0;
        refilter(keep, requested);
    }
    // The filter and the search, then the chosen moment again: the one asked for, the same one, or the nearest.
    function refilter(keep, requested) {
        const f = filters.find(x => x.id === filter) ?? filters[0];
        const q = query.trim().toLowerCase();
        const out = [];
        let hour = -1;
        for (const m of moments) {
            if (f.kinds.length && !f.kinds.includes(m.kind)) continue;
            if (q !== "" && !q.split(/\s+/).every(w => m.find.includes(w))) continue;
            const h = new Date(m.t * 1000).getHours();
            out.push(Object.assign({}, m, { heading: h !== hour, hour: h }));
            hour = h;
        }
        shown = out;
        // A moment asked for keeps the line where it was asked, on the nearest moment; otherwise the line settles on
        // the moment chosen, the latest when there was none.
        let at = -1, asked = 0;
        if (requested > 0) { asked = requested; at = nearest(asked); }
        else if (keep) at = out.findIndex(m => keyOf(m) === keep);
        if (at < 0 && out.length) at = inDay(playhead) ? nearest(playhead) : out.length - 1;
        selected = at;
        action = 0;
        if (asked > 0) playhead = asked;
        else if (at >= 0) playhead = out[at].t;
        else if (!inDay(playhead)) playhead = info.today ? info.now : (info.end ?? 1) - 1;
    }
    function inDay(t) { return t > 0 && t >= (info.start ?? 0) && t < (info.end ?? 0); }
    onFilterChanged: refilter(keyOf(current))
    onQueryChanged: refilter(keyOf(current))

    function nearest(t) {
        let best = -1, gap = Infinity;
        for (let i = 0; i < shown.length; i++) {
            const g = Math.abs(shown[i].t - t);
            if (g < gap) { gap = g; best = i; }
        }
        return best;
    }

    // --- Moving ---
    function select(i) {
        if (i < 0 || i >= shown.length) return;
        if (i !== selected) action = 0;
        selected = i;
        playhead = shown[i].t;
    }
    function step(d) { if (shown.length) select(Math.max(0, Math.min(shown.length - 1, (selected < 0 ? shown.length : selected) + d))); }
    function first() { select(0); }
    function last() { select(shown.length - 1); }
    // The next or the last hour that holds something, at its first moment.
    function hour(d) {
        if (!shown.length) return;
        const here = selected >= 0 ? shown[selected].hour : -1;
        if (d > 0) {
            const i = shown.findIndex(m => m.hour > here);
            if (i >= 0) select(i);
        } else {
            let h = -1;
            for (const m of shown) if (m.hour < here) h = m.hour;
            const i = h >= 0 ? shown.findIndex(m => m.hour === h) : (selected > 0 ? shown.findIndex(m => m.hour === here) : -1);
            if (i >= 0) select(i);
        }
    }
    // The pointer on the scale: the line follows it, the nearest moment is chosen; letting go settles on it.
    function scrub(t) {
        playhead = t;
        const i = nearest(t);
        if (i !== selected) action = 0;
        selected = i;
    }
    function settle() { if (current) playhead = current.t; }
    // The moment's button after this one, or before it; false past either end, where Tab goes on to the page's own.
    function nextAction(d) {
        const to = action + d;
        if (!current || to < 0 || to >= current.actions.length) return false;
        action = to;
        return true;
    }

    // Another day, at the same time of day.
    function goDay(d) {
        if (!d) return;
        if (playhead > 0) {
            const parts = d.split("-").map(Number);
            const clock = new Date(playhead * 1000);
            clock.setFullYear(parts[0], parts[1] - 1, parts[2]);
            target = clock.getTime() / 1000;
        }
        if (d === ymd(Date.now() / 1000)) d = "";
        day = d;
        load();
    }
    function goTo(epoch, kind) {
        if (kind) filter = kind;
        if (epoch > 0) {
            target = epoch;
            const d = ymd(epoch);
            day = d === ymd(Date.now() / 1000) ? "" : d;
        }
        load();
    }

    // --- Doing ---
    property string runKey: ""
    // Its answer is read once it has exited and both its streams are closed, whichever comes last.
    property int runCode: -1
    property int runHeard: 0
    Process {
        id: runner
        stdout: StdioCollector { id: said; onStreamFinished: { store.runHeard++; store.finish(); } }
        stderr: StdioCollector { id: complained; onStreamFinished: { store.runHeard++; store.finish(); } }
        onExited: code => { store.runCode = code; store.finish(); }
    }
    function finish() {
        if (runCode < 0 || runHeard < 2 || busy === "") return;
        const lastLine = t => String(t ?? "").trim().split("\n").filter(s => s.trim() !== "").pop() ?? "";
        const out = { state: "done", words: "", saved: "" };
        let reread = false;
        if (runCode === 0) {
            const s = lastLine(said.text);
            try { const j = JSON.parse(s); out.words = j.words ?? ""; out.saved = j.saved ?? ""; reread = j.again === true; }
            catch (e) { out.words = s; }
        } else {
            out.state = runCode === 3 ? "waits" : "failed";
            out.words = lastLine(complained.text) || Words.tr("That did not work");
        }
        tell(runKey, out);
        busy = "";
        // A copy saved beside the file is a file of today: read the day again, the same moment kept.
        // So does a change put back (takumi intent undo says again): its row then says so, and offers Undo no more.
        if (out.saved !== "" || reread) load();
    }
    function tell(key, o) { const n = Object.assign({}, outcome); n[key] = o; outcome = n; }
    function act(m, i) {
        if (!m || busy !== "" || !m.actions || i < 0 || i >= m.actions.length) return;
        const a = m.actions[i];
        runKey = keyOf(m);
        busy = runKey;
        runCode = -1;
        runHeard = 0;
        const restoring = a.run.length > 2 && a.run[2] === "restore";
        const place = info.sources?.place ?? "";
        tell(runKey, { state: "working", words: !restoring ? "" : place ? Words.tr("Getting it back from {place}…", { place: place }) : Words.tr("Getting it back from the backups…"), saved: "" });
        runner.command = a.run;
        runner.running = true;
    }
    // A command that is not a moment's (Open the copy, Turn on app history): run, then read the day again.
    Process { id: chore; onExited: store.load() }
    function run(argv) { chore.command = argv; chore.running = true; }

    // --- The backups, read as the window opens ---
    Process {
        id: indexer
        command: ["takumi", "earlier", "index", "--quiet"]
        stdout: StdioCollector {
            onStreamFinished: {
                store.indexing = false;
                if (this.text.indexOf("changed") >= 0) store.load();
            }
        }
    }
    function index() { if (!indexer.running) { indexing = true; indexer.running = true; } }
}
