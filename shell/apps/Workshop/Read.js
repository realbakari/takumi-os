.pragma library
// What the Workshop makes of the agents' records (lib/workshop/watch.py), as plain functions checked by test/workshop.js:
// what an agent was doing at a moment, what stands out on a project's world, and where a moment lies on the time bar.
// Words are the window's: these answer with what is so, never with a sentence.

const FRESH = 900;          // two agents in one file within this long is a clash (seconds)
const SPANS = [1800, 7200, 28800, 86400];

// One agent at time t: its files newest last, its runs (one entry each, however many times it was told), what it waits
// for, and what it does now: "file", "run", "ask", "think", "idle", "end" or "" before it said anything.
function know(events, t) {
    const o = { files: [], runs: [], ask: null, goal: "", doing: "", last: null, cur: null, run: null };
    const at = {};
    for (const e of events || []) {
        if (e.t > t) continue;
        if (e.k === "file") { o.files.push(e); o.doing = "file"; o.ask = null; }
        else if (e.k === "run") {
            const key = e.id || e.what;
            const was = at[key];
            if (e.state !== "now" && was && was.state === "now") { was.end = e.t; for (const k of ["state", "passed", "failed", "code", "why"]) if (e[k] !== undefined) was[k] = e[k]; }
            else { const r = Object.assign({}, e, { begun: e.t }); if (e.state !== "now") r.end = e.t; at[key] = r; o.runs.push(r); }
            o.doing = "run"; o.ask = null;
        } else if (e.k === "ask") {
            if (!(o.ask && !e.tool)) o.ask = e;        // a notice about the same question says less than the question did
            o.doing = "ask";
        } else if (e.k === "turn") { o.goal = e.goal || o.goal; o.doing = "think"; o.ask = null; }
        else if (e.k === "idle" || e.k === "end") {
            o.doing = e.k; o.ask = null;
            for (const r of o.runs) if (r.state === "now") r.state = "left";      // it never said how that one ended
        }
        o.last = e;
    }
    o.cur = o.files.length ? o.files[o.files.length - 1] : null;
    o.run = o.runs.length ? o.runs[o.runs.length - 1] : null;
    return o;
}
// The state shown: "stopped", "ended", "waiting", "failed", "working" or "rest". Now it is what the agent's card says;
// in the past, what its record says.
function state(agent, k, past) {
    if (!past) {
        if (agent.over) return "ended";
        if (agent.stopped) return "stopped";
        if (agent.observed) return "running";
        if (agent.state === "waiting") return "waiting";
        if (agent.state === "idle") return "rest";
        return k.run && k.doing === "run" && k.run.state === "bad" ? "failed" : "working";
    }
    if (k.doing === "") return "rest";
    if (k.doing === "end") return "ended";
    if (k.doing === "ask") return "waiting";
    if (k.doing === "idle") return "rest";
    return k.doing === "run" && k.run.state === "bad" ? "failed" : "working";
}
function kindOf(s) { return s === "working" || s === "running" ? "accent" : s === "waiting" ? "waiting" : s === "failed" ? "danger" : "ink"; }

function folder(rel) { const i = rel.lastIndexOf("/"); return i < 0 ? "" : rel.slice(0, i); }
function name(rel) { return rel.slice(rel.lastIndexOf("/") + 1); }
function size(e) { return e.add === null || e.add === undefined ? 24 : e.add + (e.del || 0); }

// The files changed in one project by time t: one entry a file, with who changed it and how much, the oldest first.
function changed(records, root, t, now) {
    const by = Object.create(null), late = Math.min(t, now ?? t);
    for (const s in records) for (const e of records[s]) {
        if (e.k !== "file" || e.t > t || e.root !== root) continue;
        const o = by[e.rel] ?? (by[e.rel] = { rel: e.rel, folder: folder(e.rel), name: name(e.rel), size: 0, t: 0, who: [], add: 0, del: 0 });
        o.size += size(e); o.add += e.add || 0; o.del += e.del || 0;
        if (e.t >= o.t) { o.t = e.t; o.by = s; }
        if (s !== "" && e.t > late - FRESH && o.who.indexOf(s) < 0) o.who.push(s);
    }
    return Object.keys(by).map(k => by[k]).sort((a, b) => a.t - b.t);
}
// Those as marks on the world: taller for more, dimmer as they age, never gone; the newest `most`.
function marks(files, now, t, most) {
    return files.slice(-most).map(f => ({ folder: f.folder, name: f.name, rel: f.rel,
        height: Math.min(0.42, 0.07 + Math.sqrt(f.size) * 0.024), light: 0.38 + 0.62 * Math.exp(-(t - f.t) / 420),
        kind: f.who.length > 1 ? "waiting" : Object.prototype.hasOwnProperty.call(now, f.rel) ? now[f.rel] : "ink",
        now: Object.prototype.hasOwnProperty.call(now, f.rel) }));
}
// Who else changed the file this agent is in, not long ago: a session, or "".
function clash(records, session, file, t) {
    if (!file || t - file.t > FRESH) return "";
    for (const s in records) if (s !== session && s !== "" && records[s].some(e => e.k === "file" && e.path === file.path && e.t <= t && e.t > t - FRESH)) return s;
    return "";
}
function projects(agents, records) {
    const last = {};
    for (const a of agents) if (a.root) last[a.root] = Math.max(last[a.root] ?? 0, a.over ? 0 : a.changed);
    for (const s in records) for (const e of records[s]) if (e.k === "file" && e.root) last[e.root] = Math.max(last[e.root] ?? 0, e.t);
    return last;
}
// The world an agent is on: where it last changed something, else where it was started.
function home(agent, k) { return k.cur && k.cur.root ? k.cur.root : agent.root; }

// ---- The time bar: the last minutes wide, the hours before them close together ----
function span(first, now) { const d = now - first; for (const s of SPANS) if (d <= s) return s; return SPANS[SPANS.length - 1]; }
function toX(ago, whole, width) { const k = whole / 5; return width * (1 - Math.log(1 + Math.max(0, Math.min(whole, ago)) / k) / Math.log(1 + whole / k)); }
function toAgo(x, whole, width) { const k = whole / 5; return k * (Math.pow(1 + whole / k, 1 - Math.max(0, Math.min(1, x / width))) - 1); }
function ticks(whole) { return whole <= 1800 ? [60, 300, 600, 1200, 1800] : whole <= 7200 ? [300, 900, 1800, 3600, 7200] : whole <= 28800 ? [900, 3600, 7200, 14400, 28800] : [3600, 10800, 21600, 43200, 86400]; }

// The change one step before or after t, for the arrow keys; null for now.
function step(records, only, t, by) {
    const all = [];
    for (const s in records) if (only === "" || s === only) for (const e of records[s]) if (e.k === "file") all.push(e.t);
    all.sort((a, b) => a - b);
    let at = -1;
    for (let i = 0; i < all.length; i++) if (all[i] <= t + 0.001) at = i;
    const to = at + by;
    return to >= all.length - (by > 0 ? 1 : 0) || all.length === 0 ? null : all[Math.max(0, to)];
}
// Names beside their marks, only where there is room: [{x, y, w}] wanted, boxes taken already; the first asked first.
function room(wanted, taken, h, gap) {
    const out = [];
    for (const n of wanted) {
        let put = null;
        for (const [x, y] of [[n.x + gap, n.y - h / 2], [n.x - gap - n.w, n.y - h / 2], [n.x - n.w / 2, n.y + gap]]) {
            if (x < n.left || x + n.w > n.right) continue;
            if (taken.some(b => x < b.x + b.w && x + n.w > b.x && y < b.y + b.h && y + h > b.y)) continue;
            put = { x: x, y: y, w: n.w, h: h }; break;
        }
        if (put) taken.push(put);
        out.push(put);
    }
    return out;
}
