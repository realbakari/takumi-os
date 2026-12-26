.pragma library
// The windows Super+Tab goes through (Sources/Switching.qml, docs/the-strip.md "Switching windows"). Plain functions,
// run by test/logic too.

// The most recently used first, the one you are in before all. niri keeps when each was last in use
// (focus_timestamp: https://niri-wm.github.io/niri/niri_ipc/struct.Window.html); one never used comes last, newest first.
function order(windows, focused) {
    const t = w => w.id === focused ? Infinity : w.focus_timestamp ? w.focus_timestamp.secs + w.focus_timestamp.nanos / 1e9 : -1;
    return windows.slice().sort((a, b) => t(b) - t(a) || b.id - a.id);
}
// Where the first press lands: the window before this one. From an empty workspace it is the one you came from.
function first(ids, focused, by) {
    if (!ids.length) return -1;
    if (by < 0) return ids[ids.length - 1];
    return ids[ids[0] === focused && ids.length > 1 ? 1 : 0];
}
// Of the windows found by typing, the one that fits best, the most recent of those alike, and the one you are in last.
// scores: id -> how well it fits (Atlas.js, hit).
function best(ids, scores, from) {
    let to = -1, most = 0;
    for (const id of ids) {
        const s = (scores[id] ?? 0) - (id === from ? 0.5 : 0);
        if (s > most) { most = s; to = id; }
    }
    return to;
}
// The letter a key types into the finder, "" for any other key. Super held, the keyboard's own layer turns C, X and V into
// copy, cut and paste and gives others Ctrl (default/keyd): here they are letters again.
function letter(key, text, keys) {
    if (key === keys.copy) return "c";
    if (key === keys.cut) return "x";
    if (key === keys.paste) return "v";
    if (text && text.length <= 2 && /^[\p{L}\p{N}\p{P}\p{S}]$/u.test(text)) return text;
    const c = key > 32 && key < 0x1000000 ? String.fromCodePoint(key) : "";
    return /^[\p{L}]$/u.test(c) ? c.toLowerCase() : "";
}
// The next one round, from the one chosen.
function step(ids, from, by) {
    if (!ids.length) return -1;
    const at = ids.indexOf(from);
    return ids[at < 0 ? 0 : (at + by + ids.length) % ids.length];
}
// The one chosen closed: the one that takes its place in the row, else the last.
function heir(before, after, gone) {
    if (!after.length) return -1;
    for (let i = before.indexOf(gone) + 1; i < before.length; i++) if (after.includes(before[i])) return before[i];
    return after[after.length - 1];
}
// A line of the key file: "<ms>:next", "previous", "app" or "app-previous", said within the last few seconds.
function press(line, now) {
    const m = /^(\d+):(next|previous|app|app-previous)$/.exec(String(line).trim());
    if (!m || Math.abs(now - Number(m[1])) > 5000) return null;
    return { by: m[2].endsWith("previous") ? -1 : 1, app: m[2].startsWith("app") };
}
if (typeof module !== "undefined") module.exports = { order, first, best, letter, step, heir, press };
