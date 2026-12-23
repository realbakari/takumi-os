// What Computer Health knows: every area as takumi health --json says it (lib/health.sh), the one selected, what
// fills the disk (takumi health space), and the conversation running for a verb. The commands do the work; this reads
// what they print and asks them again: every area each minute, memory, the processor and temperatures every few
// seconds while one of them is on show, and everything after a verb has run. See docs/health.md.
import QtQuick
import Quickshell
import Quickshell.Io
import "../Look"
import "../Shared"

Item {
    id: store
    visible: false

    property var areas: []             // as takumi health --json gives them
    // The order the window draws them in, from outside the computer to inside it and out again: what comes in
    // (updates), the case (security), the parts inside, what goes out (backups). An area not named here comes last.
    readonly property var order: ["updates", "security", "load", "heat", "battery", "storage", "drives", "backups"]
    readonly property var inside: ["load", "heat", "battery", "storage", "drives"]
    readonly property var shown: {
        const place = id => { const i = order.indexOf(id); return i < 0 ? order.length : i; };
        return areas.slice().sort((a, b) => place(a.id) - place(b.id));
    }
    property var byId: ({})
    property var summary: ({ summary: "", first: "", needs: 0, failed: 0 })
    property bool loaded: false
    property bool readFailed: false
    readonly property bool reading: all.running
    property string selected: Quickshell.env("TAKUMI_HEALTH_AREA") || ""
    readonly property var current: byId[selected] ?? (shown.length ? shown[0] : null)
    property var space: []             // what fills the disk, biggest first
    property bool spaceLoaded: false
    property string spaceWhy: ""             // the folders could not be measured: why, in place of "Measuring…"
    property real checkedAt: 0         // when every area was last read (ms)
    property alias talk: talker
    property bool report: false        // the report's sheet is open

    // --- Reading ---

    function refresh() { if (!all.running) all.running = true; }
    function refreshLive() { if (!all.running && !live.running) live.running = true; }
    function refreshSpace() { if (!spacer.running) spacer.running = true; }

    Process {
        id: all
        command: ["takumi", "health", "--json"]
        stdout: StdioCollector { id: allOut }
        onExited: code => { store.readFailed = code !== 0 || !store.apply(allOut.text, true); }
    }
    Process {
        id: live
        command: ["takumi", "health", "--json", "load", "heat"]
        stdout: StdioCollector { id: liveOut }
        onExited: code => { if (code === 0) store.apply(liveOut.text, false); }
    }
    Process {
        id: spacer
        command: ["takumi", "health", "space"]
        stdout: StdioCollector { id: spaceOut }
        stderr: StdioCollector { id: spaceErr }
        onExited: code => {
            if (code !== 0) {
                store.space = []; store.spaceLoaded = true;
                store.spaceWhy = (spaceErr.text || "").trim().split("\n")[0] || Words.tr("Your folders could not be measured");
                return;
            }
            try { store.space = JSON.parse(spaceOut.text); store.spaceWhy = ""; } catch (e) { store.space = []; store.spaceWhy = Words.tr("Your folders could not be measured"); }
            store.spaceLoaded = true;
        }
    }

    // A whole answer replaces everything; a live one replaces its areas and keeps the rest, so the summary is worked
    // out again from all of them (the same rule as health_json: what failed first, then what waits).
    function apply(text, whole) {
        let j = null;
        try { j = JSON.parse(text); } catch (e) { return false; }
        if (!j || !Array.isArray(j.areas) || !j.areas.length || j.areas.some(a =>
            !a || !a.id || !a.title || !["ok", "none", "waits", "failed"].includes(a.status))) return false;
        let list;
        if (whole || !areas.length) list = j.areas;
        else {
            const fresh = {};
            for (const a of j.areas) fresh[a.id] = a;
            list = areas.map(a => fresh[a.id] ?? a);
        }
        const map = {};
        for (const a of list) map[a.id] = a;
        areas = list;
        byId = map;
        const need = list.filter(a => a.status === "failed").concat(list.filter(a => a.status === "waits"));
        summary = {
            needs: need.length,
            failed: list.filter(a => a.status === "failed").length,
            summary: need.length === 0 ? Words.tr("All good") : Words.n(need.length, "{n} thing needs you", "{n} things need you"),
            first: need.length ? (String(need[0].line ?? "").toLowerCase().includes(Words.tr(need[0].title ?? "").toLowerCase()) ? need[0].line : Words.tr("{name}: {why}", { name: Words.tr(need[0].title), why: need[0].line })) : ""
        };
        if (whole) { checkedAt = Date.now(); now = checkedAt; }
        if (!byId[selected]) selected = need.length ? need[0].id : (list.length ? list[0].id : "");
        loaded = true;
        return true;
    }

    Timer { interval: Sizes.refresh; running: (store.loaded || store.readFailed) && !talker.live; repeat: true; onTriggered: store.refresh() }
    Timer {
        interval: Sizes.live
        running: store.loaded && !talker.live && (store.selected === "load" || store.selected === "heat")
        repeat: true
        onTriggered: store.refreshLive()
    }

    // --- Choosing ---

    function select(id) { if (byId[id]) selected = id; }
    function step(by, order) {         // order: the parts as the window lists them, when not as shown
        const list = order || shown;
        if (!list.length) return;
        let i = list.findIndex(a => a.id === selected);
        i = Math.max(0, Math.min(list.length - 1, (i < 0 ? 0 : i) + by));
        selected = list[i].id;
    }

    // --- Doing ---

    // A verb: a conversation runs in the window (steps, questions, the last word), anything else starts on its own.
    function run(verb) {
        if (!verb || !verb.run || !verb.run.length) return;
        if (verb.talk) talker.start(verb.run, Words.tr(verb.text));
        else Quickshell.execDetached(verb.run);
    }
    function fixSafe() { talker.start(["takumi", "doctor", "fix"], Words.tr("Fixing what is safe")); }
    function open(path) { Quickshell.execDetached(["gio", "open", path]); }

    Conversation {
        id: talker
        onFinished: { store.refresh(); store.refreshSpace(); }
    }

    // --- Words ---

    // "Looked 3 min ago" stays true without a timer per label.
    property real now: Date.now()
    Timer { interval: 30000; running: true; repeat: true; onTriggered: store.now = Date.now() }

    function checkedWords(now) {
        if (!checkedAt) return "";
        const s = Math.round((now - checkedAt) / 1000);
        if (s < 60) return Words.tr("Looked just now");
        const m = Math.round(s / 60);
        return Words.tr("Looked {n} min ago", { n: m });
    }

    Component.onCompleted: { refresh(); refreshSpace(); }
}
