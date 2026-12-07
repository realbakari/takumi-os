.pragma library
// Everything apps said today (shell/Core/Messages.qml), grouped by app, newest first. Plain JavaScript, so
// test/logic.js runs the same code under node.

function dayStart(now) { const d = new Date(now); d.setHours(0, 0, 0, 0); return d.getTime(); }

// recent: what this session heard (Sources/Notices.qml, newest first, at most `cap`), each { key, app, icon,
// summary, body, at, n, code, ... }. lines: notices.jsonl's lines, oldest first, each { ts (seconds), app, icon,
// summary, body }. started: when this session's server began (ms). Today's messages from both, newest first: the
// file adds what came before this session, or before the oldest the session still holds when it is full.
function today(recent, lines, started, now, cap) {
    const from = dayStart(now);
    const mine = (recent || []).filter(e => e && e.at >= from);
    const full = (recent || []).length >= cap;
    const before = full && recent.length ? recent[recent.length - 1].at : started;
    const older = [];
    for (let k = (lines || []).length - 1; k >= 0; k--) {
        const l = lines[k];
        if (!l || typeof l !== "object") continue;
        const at = Number(l.ts || 0) * 1000;
        // The file counts whole seconds: anything in the session's first second is the session's own.
        if (at < from || at >= Math.floor(before / 1000) * 1000) continue;
        older.push({ key: "file:" + l.ts + ":" + k, app: String(l.app || ""), icon: String(l.icon || ""), summary: String(l.summary || ""),
                     body: String(l.body || ""), at: at, n: null, code: "" });
    }
    return mine.concat(older).sort((a, b) => b.at - a.at);
}

// One group per app, the app that spoke last first; each group newest first. "An app" for a message that
// gave no name.
function groups(list) {
    const by = {}, order = [];
    for (const e of list || []) {
        const app = e.app || "An app";
        if (!by[app]) { by[app] = { app: app, icon: e.icon || "", newest: e.at, items: [] }; order.push(by[app]); }
        const g = by[app];
        g.items.push(e);
        if (e.at > g.newest) g.newest = e.at;
        if (!g.icon && e.icon) g.icon = e.icon;
    }
    for (const g of order) g.items.sort((a, b) => b.at - a.at);
    return order.sort((a, b) => b.newest - a.newest);
}

// The list as drawn: a heading for each app, then its messages.
function rows(gs) {
    const out = [];
    for (const g of gs || []) {
        out.push({ head: true, key: "app:" + g.app, app: g.app, icon: g.icon, count: g.items.length });
        for (const e of g.items) out.push(Object.assign({ head: false }, e));
    }
    return out;
}

// The next message from `at` going `dir` (+1 down, -1 up); headings are passed over. Stays at the end.
function step(rs, at, dir) {
    const n = (rs || []).length;
    for (let k = at + dir; k >= 0 && k < n; k += dir) if (!rs[k].head) return k;
    return at >= 0 && at < n && !rs[at].head ? at : first(rs);
}
function first(rs) { for (let k = 0; k < (rs || []).length; k++) if (!rs[k].head) return k; return -1; }
function last(rs) { for (let k = (rs || []).length - 1; k >= 0; k--) if (!rs[k].head) return k; return -1; }

// A one-time code is offered for copying only while it can still work: `keep` ms after it came.
function copyable(e, now, keep) { return !!(e && e.code) && now - e.at < keep; }

if (typeof module !== "undefined") module.exports = { dayStart: dayStart, today: today, groups: groups, rows: rows, step: step, first: first, last: last, copyable: copyable };
