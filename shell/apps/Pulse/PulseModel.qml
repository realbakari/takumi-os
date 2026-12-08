// What Pulse knows: a reading of this computer every two seconds from `takumi pulse watch` (lib/pulse.sh), the
// last two minutes of them kept for the band, and which program is chosen. Nothing is kept once the window
// closes. Asking a program to quit and ending one are each one `takumi pulse quit`. See docs/pulse.md.
import QtQuick
import Quickshell
import Quickshell.Io
import "../Look"

Item {
    id: store
    visible: false

    property bool loaded: false
    property bool failed: false            // the reader ended: no /proc, or no jq
    property var now: null                 // the latest reading
    property var past: []                  // the readings kept, oldest first: { cpu, by: { id: cpu } }
    property var titles: ({})              // id -> name, for every program seen while the window is open
    property int beat: 0                   // counts readings: the band repaints on it
    property int chosenId: -1
    readonly property var programs: now ? now.programs : []
    readonly property var chosen: programs.find(p => p.id === chosenId) ?? null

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
        if (b >= 1073741824) return Words.tr("{n} GB", { n: (b / 1073741824).toFixed(b < 10737418240 ? 1 : 0) });
        if (b >= 1048576) return Words.tr("{n} MB", { n: Math.round(b / 1048576) });
        return Words.tr("{n} KB", { n: Math.round(b / 1024) });
    }
    function share(v) { return (v >= 10 ? Math.round(v) : v.toFixed(1)) + "%"; }
    function since(at) {
        if (!now) return "";
        const s = Math.max(0, now.at - at), m = Math.floor(s / 60), h = Math.floor(m / 60), d = Math.floor(h / 24);
        if (d > 0) return Words.n(d, "started {n} day ago", "started {n} days ago");
        if (h > 0) return Words.n(h, "started {n} hour ago", "started {n} hours ago");
        if (m > 0) return Words.n(m, "started {n} minute ago", "started {n} minutes ago");
        return Words.tr("started just now");
    }
    function step(by) {
        const list = programs;
        if (list.length === 0) return;
        const at = list.findIndex(p => p.id === chosenId);
        chosenId = list[Math.max(0, Math.min(list.length - 1, at < 0 ? 0 : at + by))].id;
    }
    function quit(id, force) { Quickshell.execDetached(["takumi", "pulse", "quit", String(id)].concat(force ? ["--force"] : [])); }

    Process {
        id: watch
        command: ["takumi", "pulse", "watch"]
        running: true
        stdout: SplitParser {
            onRead: line => {
                let j = null;
                try { j = JSON.parse(line); } catch (e) { return; }
                const by = {};
                for (const p of j.programs) { if (p.cpu > 0) by[p.id] = p.cpu; store.titles[p.id] = p.name; }
                // The first two readings are this window opening, which is Pulse's own work: they are shown in
                // the list but do not start the band.
                if (store.beat >= 2) store.past.push({ cpu: j.cpu, by: by });
                if (store.past.length > Sizes.kept) store.past.shift();
                store.now = j;
                store.loaded = true;
                store.beat++;
            }
        }
        onExited: store.failed = true
    }
}
