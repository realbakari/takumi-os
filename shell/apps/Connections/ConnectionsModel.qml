// What `takumi connections --json` says, read every few seconds while the window is open and not held, and
// what follows from it: the programs and the places, what opened and closed between two readings, and how
// many connections there were at each reading. It keeps nothing once the window closes.
import QtQuick
import Quickshell
import Quickshell.Io
import "../Look"

Item {
    id: store
    visible: false

    property bool loaded: false
    property bool failed: false              // the command did not answer: ss or jq is missing
    property string failedWhy: ""            // its own reason, the last line it said on stderr
    property bool held: false                // the picture is kept still
    property bool places: false              // can a country be told at all
    property var here: null                  // { city, lat, lon } or null
    property var links: []
    property var doors: []
    property var programs: []                // [{ name, count, far: [words], links: [...] }], the busiest first
    property var spots: []                   // [{ code, country, lat, lon, count, programs: [names] }]
    property int world: 0                    // connections out past this network,
    property int network: 0                  // on it,
    property int self: 0                     // and inside this computer
    property int unplaced: 0                 // to the world, country not known
    property var log: []                     // [{ at, opened, program, far, what }], the newest first
    property var trend: []                   // how many connections at each reading, the oldest first
    property string readAt: ""              // when the picture was last read, to the second, as the clock is set,
    property string readMinute: ""          // and to the minute
    property string chosen: "\n"             // the program picked, by name; "\n" is none ("" is a real name)
    property string drawn: ""                // what the map last drew, as text, to tell a change from none
    property int most: 0                     // the busiest program's count
    property var seen: null                  // the last reading's connections, by key

    function far(link) {
        if (link.kind === "self") return Words.tr("this computer");
        if (link.kind === "network") return Words.tr("this network");
        return link.country ? link.country : link.code ? link.code : Words.tr("somewhere not known");   // a country the place table lacks is its two letters
    }
    function named(program) { return program === "" ? Words.tr("Programs that are not yours") : program; }
    function key(link) { return JSON.stringify([link.proto, link.to, link.port, link.program, link.pid, link.way]); }
    function stamp() { return Style.formatTime(new Date(), true); }

    property string query: ""
    readonly property var matches: filtered(programs, query)
    function filtered(list, text) {
        const word = text.trim().toLocaleLowerCase();
        return word === "" ? list : list.filter(p => named(p.name).toLocaleLowerCase().includes(word));
    }
    // What a port is for (lib/connections.sh, what), in the person's language: "a remote shell", "port 8123".
    function purpose(what) {
        const m = /^port (\d+)$/.exec(what);
        return m ? Words.tr("port {n}", { n: m[1] }) : Words.tr(what);
    }
    function take(v) {
        if (held) return;
        // These keys come from outside QML. Even "constructor" is a valid program name.
        const links = v.links ?? [], by = Object.create(null), at = Object.create(null), now = Object.create(null), when = stamp();
        const counts = Object.create(null);
        let world = 0, network = 0, self = 0, unplaced = 0;
        for (const l of links) {
            if (l.kind === "world") { world++; if (!l.code) unplaced++; } else if (l.kind === "network") network++; else self++;
            const p = by[l.program] ?? (by[l.program] = { name: l.program, count: 0, far: [], what: [], links: [] });
            p.count++; p.links.push(l);
            if (p.what.indexOf(l.what) < 0) p.what.push(l.what);
            const f = far(l);
            if (p.far.indexOf(f) < 0) p.far.push(f);
            if (l.code && l.lat !== null) {
                const s = at[l.code] ?? (at[l.code] = { code: l.code, country: l.country, lat: l.lat, lon: l.lon, count: 0, programs: [] });
                s.count++;
                if (s.programs.indexOf(l.program) < 0) s.programs.push(l.program);
            }
            // Parallel connections from one process to the same service have the same endpoint.
            const endpoint = key(l);
            counts[endpoint] = (counts[endpoint] ?? 0) + 1;
            now[endpoint + "|" + counts[endpoint]] = l;
        }
        // What opened and what closed since the last reading. The first reading logs nothing: those were
        // already open when you looked.
        if (seen !== null) {
            const fresh = [];
            for (const k in now) if (!(k in seen)) fresh.push({ at: when, opened: true, program: now[k].program, far: far(now[k]), what: now[k].what });
            for (const k in seen) if (!(k in now)) fresh.push({ at: when, opened: false, program: seen[k].program, far: far(seen[k]), what: seen[k].what });
            if (fresh.length > 0) log = fresh.concat(log).slice(0, Sizes.logged);
        }
        seen = now;
        store.links = links;
        store.doors = v.doors ?? [];
        store.places = v.places === true;
        store.programs = Object.keys(by).map(k => by[k]).sort((a, b) => b.count - a.count || a.name.localeCompare(b.name));
        // The map draws again only when what it shows has changed: the same places with the same counts are
        // left as they are, so a quiet computer costs nothing.
        const spots = Object.keys(at).map(k => at[k]).sort((a, b) => b.count - a.count || a.code.localeCompare(b.code));
        const drawn = JSON.stringify([spots, v.here ?? null]);
        if (drawn !== store.drawn) { store.drawn = drawn; store.spots = spots; store.here = v.here ?? null; }
        store.most = store.programs.length > 0 ? store.programs[0].count : 0;
        store.world = world; store.network = network; store.self = self; store.unplaced = unplaced;
        store.trend = trend.concat([links.length]).slice(-Sizes.kept);
        store.readAt = when; store.readMinute = Style.formatTime(new Date());
        if (chosen !== "\n" && !(chosen in by)) chosen = "\n";
        store.failed = false; store.failedWhy = "";
        store.loaded = true;
    }

    Process {
        id: reader
        command: ["takumi", "connections", "--json"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (store.held) return;
                let v = null;
                try { v = JSON.parse(this.text); } catch (e) { v = null; }
                // A reading that fails keeps the last picture, when there was one; the sentence says when it is from.
                if (v && Array.isArray(v.links)) store.take(v);
                else { store.failed = true; store.loaded = true; store.failedWhy = readerErr.text.trim().split("\n").pop() || ""; }
            }
        }
        // stderr may finish after stdout: its last line is taken again then, so the reason is never cut short.
        stderr: StdioCollector { id: readerErr; onStreamFinished: if (store.failed && !store.held) store.failedWhy = (this.text || "").trim().split("\n").pop() || store.failedWhy }
    }
    function read() { if (!held && !reader.running) reader.running = true; }
    Timer {
        interval: Sizes.every
        repeat: true
        running: !store.held
        triggeredOnStart: true
        onTriggered: store.read()
    }
}
