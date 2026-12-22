.pragma library
// Your work, as Super+O shows it (Core/Work.qml, docs/the-strip.md "Your work"): where niri draws each workspace while
// the overview is open, what each one is about, and what is said first. Plain functions, run by test/logic too.

// Where niri 26.04 puts the workspaces in its overview, as src/layout/monitor.rs works it out: each the screen times the
// zoom, rounded up to whole device pixels, in the middle, a tenth of the screen's height (zoomed) between them.
// https://github.com/niri-wm/niri/blob/v26.04/src/layout/monitor.rs
function frame(width, height, scaling, zoom) {
    const s = scaling > 0 ? scaling : 1;
    const w = Math.ceil(width * zoom * s - 1e-6) / s, h = Math.ceil(height * zoom * s - 1e-6) / s;
    const gap = Math.max(1, Math.round(height * 0.1 * zoom * s)) / s;
    return { w: w, h: h, gap: gap, pitch: h + gap, x: Math.round((width - w) / 2 * s) / s, y: Math.round((height - h) / 2 * s) / s };
}
// The top of the workspace at place i while niri shows place `at` (between two while it slides).
function top(f, i, at) { return f.y + (i - at) * f.pitch; }

// niri's own slide between workspaces: a spring that never swings past, stiffness 1000 (defaults.kdl workspace-switch).
// Where it is t seconds on, from `from` moving at v a second, on its way to `to`; done once it is within a thousandth.
function slide(from, v, to, t) {
    const w = Math.sqrt(1000), x = from - to, c = v + w * x, e = Math.exp(-w * t);
    const at = to + (x + c * t) * e, speed = (c - w * (x + c * t)) * e;
    return Math.abs(at - to) < 0.001 && Math.abs(speed) < 0.01 ? { at: to, v: 0, done: true } : { at: at, v: speed, done: false };
}

// How much an agent wants of you: its question on the card, one asked in its own window, at work, finished.
function rank(a, ask) { return ask && ask.session === a.session ? 0 : a.state === "waiting" ? 1 : a.state === "working" ? 2 : 3; }

// Whose question it is: the session that said so, else the only agent of that name. null when nobody can tell, and
// the question then stays in the Core.
function asker(agents, session, who) {
    if (session) return agents.find(a => a.session === session) || null;
    const same = agents.filter(a => a.name === who);
    return same.length === 1 ? same[0] : null;
}

// The last part of a folder an agent works in, as a name, when it says something: not your home, nor ~/Work itself.
function folder(dir, home) {
    const d = String(dir || "").replace(/\/+$/, "");
    if (!d || d === home || d === home + "/Work") return "";
    const n = d.slice(d.lastIndexOf("/") + 1);
    return n.charAt(0).toUpperCase() + n.slice(1);
}

// How wide the columns before the one in use are. niri does not say where it has scrolled a strip to, only that the
// one in use is whole inside the workspace's frame: so the strip starts at most this far left of the frame, and that is
// what may run under the names.
function reach(live, active, pos) {
    const at = active ? pos(active)[0] : Infinity, wide = {};
    if (at === Infinity) return 0;
    for (const w of live) { const c = pos(w)[0]; if (c < at) wide[c] = Math.max(wide[c] || 0, (w.layout.tile_size || [0])[0]); }
    return Object.keys(wide).reduce((n, c) => n + wide[c] + 10, 0);
}

// A name inside a sentence: cut after a whole word, so the sentence still says its end.
function brief(name, most) {
    const n = String(name).trim();
    if (n.length <= most) return n;
    const cut = n.slice(0, most), space = cut.lastIndexOf(" ");
    return (space > most / 2 ? cut.slice(0, space) : cut).replace(/[\s,;:.]+$/, "") + "…";
}

// One entry a workspace, in niri's order. kind: "work" (windows, or a name of yours), "aside" (only what you minimised)
// or "fresh" (the empty one at the end). known: it has a name of yours, or its agent's folder names it; else the
// apps in it do, in the order they stand. appName(window) is the app as the Core names it.
function bands(spaces, windows, hidden, agents, ask, minutes, home, socket, appName) {
    const parked = new Set(hidden);
    return spaces.map((ws, i) => {
        const all = windows.filter(w => w.workspace_id === ws.id), live = all.filter(w => !parked.has(w.id));
        const pos = w => (w.layout && w.layout.pos_in_scrolling_layout) || [Infinity, w.id];
        live.sort((a, b) => pos(a)[0] - pos(b)[0] || pos(a)[1] - pos(b)[1] || a.id - b.id);
        const here = agents.filter(a => a.window !== null && live.some(w => w.id === a.window));
        here.sort((a, b) => rank(a, ask) - rank(b, ask) || (b.changed || 0) - (a.changed || 0));
        const agent = here[0] || null, named = ws.name || "", dir = agent ? folder(agent.dir, home) : "";
        const apps = [];
        for (const w of live) { const n = appName(w); if (n && !apps.includes(n)) apps.push(n); }
        const m = minutes || {}, active = live.find(w => w.id === ws.active_window_id);
        return { id: ws.id, at: i, idx: ws.idx, current: !!ws.is_active,
            kind: live.length || named ? "work" : all.length ? "aside" : "fresh",
            name: named || dir, known: !!(named || dir), yours: !!named, apps: apps, count: live.length, aside: all.length - live.length,
            agent: agent, asking: !!agent && rank(agent, ask) === 0, others: Math.max(0, here.length - 1),
            minutes: (named ? m["n:" + named] || 0 : 0) + (m["i:" + ws.id + "@" + socket] || 0),
            reach: reach(live, active, pos) };
    });
}

// What the headline is about: a question, then what is waiting in its own window, then an agent at work.
function lead(list) {
    const b = list.filter(x => x.kind === "work");
    const asks = b.filter(x => x.asking || (x.agent && x.agent.state === "waiting"));
    if (asks.length) return { why: "waits", band: asks.find(x => x.asking) || asks[0], many: asks.length };
    const busy = b.filter(x => x.agent && x.agent.state === "working");
    if (busy.length) return { why: "works", band: busy[0], many: busy.length };
    return { why: "", band: b.find(x => x.current) || null, many: 0 };
}

// The steps worth showing, `room` at most: the one it is on, what was done just before it and what comes next.
function steps(plan, room) {
    const p = plan || [];
    if (p.length <= room) return p;
    let on = p.findIndex(s => s.state === "in_progress");
    if (on < 0) on = p.findIndex(s => s.state !== "completed");
    if (on < 0) on = p.length - 1;
    const first = Math.max(0, Math.min(p.length - room, on - Math.max(1, room - 2)));
    return p.slice(first, first + room);
}
function done(plan) { return (plan || []).filter(s => s.state === "completed").length; }
// The step it is on, counted from one: "3 of 5" while the third is under way.
function reached(plan) { const p = plan || [], d = done(p); return Math.min(p.length, p.some(s => s.state === "in_progress") ? d + 1 : d); }

if (typeof module !== "undefined") module.exports = { frame, top, slide, rank, asker, folder, bands, lead, steps, done, reached, reach, brief };
