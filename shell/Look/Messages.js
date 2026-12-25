.pragma library
// Everything apps said today (shell/Core/Messages.qml), grouped by app, newest first. Plain JavaScript, so
// test/logic.js runs the same code under node.

function dayStart(now) { const d = new Date(now); d.setHours(0, 0, 0, 0); return d.getTime(); }

// recent: what this session heard (Sources/Notices.qml, newest first, at most `cap`), each { key, app, icon,
// summary, body, at, n, code, urgent, ... }. lines: notices.jsonl's lines, oldest first, each { ts (seconds), app,
// icon, summary, body, urgency }. started: when this session's server began (ms). Today's messages from both, newest first: the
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
                     body: String(l.body || ""), at: at, n: null, code: "", urgent: l.urgency === "critical" });
    }
    return mine.concat(older).sort((a, b) => b.at - a.at);
}

// The same message again: same app, same words, the newer within `within` ms of the older. An app that says
// "Backup failed" every five minutes takes one card with a count, not a column of them.
function same(a, b, within) {
    if (!a || !b || !(a.summary || a.body)) return false;
    return (a.app || "") === (b.app || "") && (a.summary || "") === (b.summary || "") && (a.body || "") === (b.body || "")
        && Math.abs((a.at || 0) - (b.at || 0)) <= within;
}
// A newest-first list with each run of the same message folded into its newest: `times` says how many, `since`
// when the first came. The newest keeps its buttons; the ones folded in are said already.
function collapse(items, within) {
    const out = [];
    for (const e of items || []) {
        const top = out.length ? out[out.length - 1] : null;
        if (top && same(top, e, within) && (top.since || top.at) - e.at <= within) {
            out[out.length - 1] = Object.assign({}, top, { times: (top.times || 1) + (e.times || 1), since: e.since || e.at, folded: (top.folded || []).concat(e.key) });
        } else out.push(e);
    }
    return out;
}
// Whether a row is the message `key` names, or stands for it since the same words came again.
function holds(r, key) { return !!r && !r.head && !!key && (r.key === key || (r.folded || []).indexOf(key) >= 0); }
const twinWindow = 10 * 60 * 1000;
// The newest of each different message, at most `most` of them: a short list (Today) never spends two lines on the
// same words.
function different(list, most) {
    const out = [];
    for (const e of list || []) {
        if (out.length >= most) break;
        if (!out.some(o => same(o, e, Infinity))) out.push(e);
    }
    return out;
}

// One group per app, the app that spoke last first; each group newest first, the same message said again folded
// into one (collapse), which keeps the keys of those under it. "An app" for a message that gave no name.
function groups(list) {
    const by = {}, order = [];
    for (const e of list || []) {
        const app = e.app || "An app";
        if (!by[app]) { by[app] = { app: app, icon: e.icon || "", entry: e.entry || "", newest: e.at, items: [] }; order.push(by[app]); }
        const g = by[app];
        g.items.push(e);
        if (e.at > g.newest) g.newest = e.at;
        if (!g.icon && e.icon) g.icon = e.icon;
        if (!g.entry && e.entry) g.entry = e.entry;
    }
    for (const g of order) { g.items.sort((a, b) => b.at - a.at); g.items = collapse(g.items, twinWindow); }
    return order.sort((a, b) => b.newest - a.newest);
}

// The list as drawn: a heading for each app, then its messages.
function rows(gs) {
    const out = [];
    for (const g of gs || []) {
        out.push({ head: true, key: "app:" + g.app, app: g.app, icon: g.icon, entry: g.entry, count: g.items.length });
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

// The window of the app that sent a message, for a press on a message that has no action of its own: the
// window whose app id is the message's desktop entry, else one whose id ends as the entry's last part
// ("org.gnome.Nautilus" for "nautilus"), else one whose id is the app's name. Among several, the one used last.
// windows: niri's Window objects. null when the app has no window open.
function senderWindow(windows, app, entry) {
    const norm = s => String(s || "").toLowerCase().replace(/\.desktop$/, "");
    const tail = s => s.split(".").pop();
    const e = norm(entry), a = norm(app).replace(/\s+/g, "");
    const fit = w => {
        const id = norm(w.app_id);
        if (!id) return 0;
        if (e && id === e) return 3;
        if (e && tail(id) === tail(e)) return 2;
        if (a && (id === a || tail(id) === a)) return 1;
        return 0;
    };
    let best = null, bestFit = 0;
    for (const w of windows || []) {
        if (!w) continue;
        const f = fit(w);
        if (!f) continue;
        const used = w.focus_timestamp ? Number(w.focus_timestamp.secs || 0) * 1e9 + Number(w.focus_timestamp.nanos || 0) : 0;
        const bestUsed = best && best.focus_timestamp ? Number(best.focus_timestamp.secs || 0) * 1e9 + Number(best.focus_timestamp.nanos || 0) : 0;
        if (f > bestFit || (f === bestFit && used > bestUsed)) { best = w; bestFit = f; }
    }
    return best;
}

// A one-time code is offered for copying only while it can still work: `keep` ms after it came.
function copyable(e, now, keep) { return !!(e && e.code) && now - e.at < keep; }

// A code in the groups a person reads it in: 482 913, 1234 5678; one of four or five stays whole.
function codeParts(code) {
    const c = String(code || ""), half = Math.floor(c.length / 2);
    return c.length < 6 ? (c ? [c] : []) : [c.slice(0, half), c.slice(half)];
}

if (typeof module !== "undefined") module.exports = { codeParts: codeParts, dayStart: dayStart, today: today, groups: groups, different: different, rows: rows, step: step, first: first, last: last, copyable: copyable, same: same, collapse: collapse, holds: holds, senderWindow: senderWindow, twinWindow: twinWindow };
