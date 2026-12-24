// One project's world and what is on it: it turns to face the work, an agent's light flies from file to file, a
// temporary file that was cleared falls. It is drawn again only while something of that moves; a world where nothing
// happens costs nothing. Words and buttons over it are Worlds.qml's, which asks places back from here.
import QtQuick
import "../Look"
import "Read.js" as Read

Item {
    id: face
    property var store: null
    property string root: ""
    property bool lead: false
    property real radius: 100
    property real cx: width / 2
    property real cy: height / 2
    property var agents: []                  // the ones on this world
    property var things: []                  // what circles it: rocks and moons, as Worlds gave them their places
    property string hot: ""                  // the agent pointed at: the world turns to its file
    property int frames: 0                   // goes up with each picture: places on the ground are read again
    property bool settled: true              // it is not turning
    readonly property bool ready: loader.status === Loader.Ready && globe !== null
    readonly property bool failed: loader.status === Loader.Error
    readonly property var globe: loader.item
    readonly property var land: store && store.worlds[root] ? store.worlds[root].land : []
    readonly property var files: { if (!store) return []; store.beat; return Read.changed(store.records, root, store.past ? store.view : Infinity, fresh); }
    readonly property real fresh: store ? Math.floor(store.clock / 30) * 30 : 0
    // The mood of the place: someone waits for you, a run failed, someone works, or nobody does.
    readonly property string mood: {
        const s = agents.map(a => a.shown);
        return s.includes("waiting") ? "waiting" : s.includes("failed") ? "danger" : (s.includes("working") || s.includes("running")) ? "accent" : "ink";
    }
    Activity {
        z: 1
        store: face.store
        session: face.lead && !face.land.length && !face.files.length && face.radius >= Style.space(100)
            ? (face.agents.find(a => a.s === face.hot) ?? face.agents[0])?.s ?? "" : ""
        width: Math.round(face.radius * 1.38)
        x: Math.round(face.cx - width / 2)
        y: Math.round(face.cy - height / 2)
    }
    function spot(rel, above) { frames; return ready ? globe.place(Read.folder(rel), Read.name(rel), above ?? 0) : null; }
    function flier(i) { frames; return ready ? globe.flierPlace(i) : null; }
    function orbit(app, i, n) { return ready ? globe.orbitPlace(app, i, n) : Qt.point(cx, cy); }

    Loader {
        id: loader
        anchors.fill: parent
        source: "Globe.qml"
        onLoaded: { face.first = true; face.dress(); }
    }
    property bool first: true
    property var flights: ({})               // session -> {to, from, at}
    property bool held: false
    property real tyaw: 0
    property real tpitch: 0.2

    // What is on the world, given to it anew when something changed.
    function dress() {
        if (!ready || !store) return;
        const t = store.t, now = Object.create(null), look = [], flying = [];
        for (const a of agents) {
            const k = a.know;
            if (!k.cur || k.cur.root !== root) continue;
            if (a.shown === "working" || a.shown === "waiting" || a.shown === "failed") now[k.cur.rel] = Read.kindOf(a.shown);
        }
        const busy = agents.filter(a => a.know.cur && a.know.cur.root === root), work = busy.filter(a => a.shown !== "ended" && a.shown !== "rest");
        for (const a of (work.length ? work : busy)) if (hot === "" || !busy.some(b => b.s === hot) || a.s === hot) look.push({ folder: Read.folder(a.know.cur.rel), name: Read.name(a.know.cur.rel) });
        for (const a of busy) {
            const mates = busy.filter(b => b.know.cur.rel === a.know.cur.rel), apart = mates.length > 1 ? mates.indexOf(a) * 2 / (mates.length - 1) - 1 : 0;
            const k = a.know, was = flights[a.s];
            if (!was || was.to !== k.cur.rel) flights[a.s] = { to: k.cur.rel, from: was && !store.past && !Style.reduceMotion ? was.to : "", at: was && !store.past && !Style.reduceMotion ? Date.now() : 0 };
            const f = flights[a.s], age = Date.now() - f.at, rest = a.shown === "ended" || a.shown === "rest" || a.shown === "stopped";
            flying.push({ folder: Read.folder(k.cur.rel), name: Read.name(k.cur.rel), fromFolder: Read.folder(f.from), fromName: Read.name(f.from), way: Math.min(1, age / Sizes.flight),
                trail: f.from === "" ? 0 : Math.max(0, 1 - Math.max(0, age - Sizes.flight) / (Sizes.trail - Sizes.flight)), kind: rest ? "ink" : Read.kindOf(a.shown), rest: rest, bright: rest ? 0.5 : 0.9, apart: apart });
        }
        globe.points = lead ? Math.round(Math.min(Sizes.pointsMost, Sizes.points * Math.max(1, Math.pow(radius / Sizes.pointsAt, 1.7)))) : Sizes.pointsSmall;
        globe.land = land;
        globe.radius = radius; globe.centreX = cx; globe.centreY = cy;
        globe.air = mood === "accent" ? Theme.accent : mood === "waiting" ? Theme.waiting : mood === "danger" ? Theme.danger : Theme.foreground;
        globe.quiet = mood === "ink" ? Sizes.airRest : 1;
        globe.marks = Read.marks(files, now, t, Sizes.marks);
        globe.fliers = flying;
        globe.around = things.map(o => ({ app: o.app, index: o.at, of: o.of, size: o.size, gone: o.fell ? Math.min(1, (Date.now() - o.fell) / Sizes.fall) : 0 }));
        if (look.length && !held) { const f = globe.facing(look); tyaw = f.yaw; tpitch = f.pitch; }
        if (first || Style.reduceMotion) { first = false; globe.yaw = tyaw; globe.pitch = tpitch; settled = true; }
        frames++;
        move.start();
    }
    readonly property bool flies: Object.keys(flights).some(s => Date.now() - flights[s].at < Sizes.trail) || things.some(o => o.fell && Date.now() - o.fell < Sizes.fall)
    Timer {
        id: move
        property real last: 0
        interval: Sizes.frame; repeat: true
        onRunningChanged: last = Date.now()
        onTriggered: {
            const g = face.globe;
            if (!g) { stop(); return; }
            const dt = Math.min(0.1, (Date.now() - last) / 1000); last = Date.now();
            const dy = face.tyaw - g.yaw, dp = face.tpitch - g.pitch;
            const far = !face.held && (Math.abs(dy) > 0.004 || Math.abs(dp) > 0.004);
            if (far) { const s = 1 - Math.exp(-dt * Sizes.turning); g.yaw += dy * s; g.pitch += dp * s; }
            const now = Date.now(), flies = Object.keys(face.flights).some(s => now - face.flights[s].at < Sizes.trail), falls = face.things.some(o => o.fell && now - o.fell < Sizes.fall);
            face.settled = Math.abs(dy) < 0.05 && !face.held;
            if (flies || falls) face.redress();
            face.frames++;
            if (!far && !flies && !falls) stop();
        }
    }
    // Only what moves by itself, from the same facts.
    function redress() {
        const now = Date.now();
        const busy = agents.filter(a => a.know.cur && a.know.cur.root === root);
        globe.fliers = globe.fliers.map((f, i) => {
            const w = busy[i] ? flights[busy[i].s] : null;
            if (!w) return f;
            const age = now - w.at;
            return Object.assign({}, f, { way: Math.min(1, age / Sizes.flight), trail: w.from === "" ? 0 : Math.max(0, 1 - Math.max(0, age - Sizes.flight) / (Sizes.trail - Sizes.flight)) });
        });
        globe.around = things.map(o => ({ app: o.app, index: o.at, of: o.of, size: o.size, gone: o.fell ? Math.min(1, (now - o.fell) / Sizes.fall) : 0 }));
    }
    Timer { id: soon; interval: 0; onTriggered: face.dress() }
    function later() { soon.start(); }
    onAgentsChanged: later()
    onThingsChanged: later()
    onLandChanged: later()
    onFilesChanged: later()
    onHotChanged: later()
    onRadiusChanged: later()
    onCxChanged: later()
    onCyChanged: later()
    onRootChanged: { first = true; flights = ({}); held = false; later(); }
    Connections { target: Theme; function onRevisionChanged() { face.later(); } }

    // Turned by hand, or by the keys: it stays as you left it a moment, then goes back to the work.
    function turn(dx, dy) {
        if (!ready) return;
        held = true; settled = false; letGo.restart();
        globe.yaw += dx / radius; globe.pitch = Math.max(-Sizes.tilt, Math.min(Sizes.tilt, globe.pitch + dy / radius));
        frames++;
    }
    Timer { id: letGo; interval: Sizes.hold; onTriggered: { face.held = false; face.dress(); } }
}
