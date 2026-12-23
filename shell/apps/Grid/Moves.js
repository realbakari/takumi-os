.pragma library
// Where the arrows go, what a choice of cells is called and what pointing at one writes into a formula, in plain
// JavaScript so test/grid runs the same code under node. Rows and columns count from nought; an area is
// [top, left, bottom, right]. See docs/grid.md.
var ROWS = 20000, COLS = 702;

function letters(c) { let s = ""; for (c++; c > 0; c = Math.floor((c - 1) / 26)) s = String.fromCharCode(65 + (c - 1) % 26) + s; return s; }
function cellName(r, c) { return letters(c) + (r + 1); }
function areaOf(r, c, r2, c2) { return [Math.min(r, r2), Math.min(c, c2), Math.max(r, r2), Math.max(c, c2)]; }
function whole(a) { return { rows: a[1] === 0 && a[3] === COLS - 1, columns: a[0] === 0 && a[2] === ROWS - 1 }; }
function areaName(a) {
    const w = whole(a);
    if (w.columns && !w.rows) return letters(a[1]) + ":" + letters(a[3]);
    if (w.rows) return (a[0] + 1) + ":" + (a[2] + 1);
    return a[0] === a[2] && a[1] === a[3] ? cellName(a[0], a[1]) : cellName(a[0], a[1]) + ":" + cellName(a[2], a[3]);
}
function holds(a, r, c) { return r >= a[0] && r <= a[2] && c >= a[1] && c <= a[3]; }

// The command tells us exactly which rows or columns changed. A deleted cell,
// a sort or a rewrite without a single known shift needs the writer's decision.
function destination(r, c, came) {
    if (!came.moves) return [r, c];
    const s = came.shift;
    if (!s || typeof s.down !== "boolean" || !Number.isInteger(s.at) || s.at < 0 || !Number.isInteger(s.delta)) return null;
    const index = s.down ? r : c;
    if (index < s.at) return [r, c];
    const next = index + s.delta;
    if (next < s.at || next >= (s.down ? ROWS : COLS)) return null;
    return s.down ? [next, c] : [r, next];
}

// jump: Ctrl and an arrow. To the end of what is filled, or over the empty to the next that is; last is how far the
// table is in use, so it ends there and not at row 20,000.
function jump(filled, r, c, dr, dc, last) {
    const end = dr > 0 ? Math.max(r, last[0]) : dc > 0 ? Math.max(c, last[1]) : 0;
    const at = () => dr ? r : c, step = () => { r += dr; c += dc; };
    if (at() === end) return [r, c];
    const run = filled(r, c) && filled(r + dr, c + dc);
    step();
    while (at() !== end && (run ? filled(r + dr, c + dc) : !filled(r, c))) step();
    return [r, c];
}

// Whether a cell pressed now belongs in the formula being typed: after = or an operator, a bracket or a comma, not in
// words between quotes.
function canPoint(text, caret) {
    if (text[0] !== "=") return false;
    const before = text.slice(0, caret);
    if ((before.match(/"/g) || []).length % 2 === 1) return false;
    return /[=(,;+\-*\/^&<>:\u00d7\u00f7\u2212]\s*$/.test(before);
}

// F4: A1, $A$1, A$1, $A1 and round again, for the reference the caret is in or at the end of.
function pin(text, caret) {
    const rx = /(\$?)([A-Za-z]{1,3})(\$?)([0-9]{1,5})(?![\w(])/g;
    let m, hit = null;
    if (text[0] !== "=") return null;
    while ((m = rx.exec(text)) !== null)
        if (m.index <= caret && caret <= m.index + m[0].length && !/[\w.\]]/.test(text[m.index - 1] || "")) hit = m;
    if (!hit) return null;
    const now = (hit[1] ? 2 : 0) + (hit[3] ? 1 : 0), next = { 0: 3, 3: 1, 1: 2, 2: 0 }[now];
    const put = (next & 2 ? "$" : "") + hit[2].toUpperCase() + (next & 1 ? "$" : "") + hit[4];
    return { text: text.slice(0, hit.index) + put + text.slice(hit.index + hit[0].length), caret: hit.index + put.length };
}

// Where each column starts, from what each is wide: starts(widths, count, usual, scale), one more than there are.
function starts(widths, count, usual, scale) {
    const xs = [0];
    for (let c = 0; c < count; c++) xs.push(xs[c] + Math.max(1, Math.round((widths[c] || usual) * scale)));
    return xs;
}
// The column a place falls in; past the last, the last.
function columnAt(xs, x) {
    let lo = 0, hi = xs.length - 2;
    while (lo < hi) { const mid = (lo + hi + 1) >> 1; if (xs[mid] <= x) lo = mid; else hi = mid - 1; }
    return lo;
}
// A choice carried on by its corner: along the way the pointer went furthest, never both.
function carried(a, r, c) {
    const down = r > a[2] ? r - a[2] : r < a[0] ? r - a[0] : 0, across = c > a[3] ? c - a[3] : c < a[1] ? c - a[1] : 0;
    if (Math.abs(down) >= Math.abs(across)) return down === 0 ? a : [Math.min(a[0], r), a[1], Math.max(a[2], r), a[3]];
    return [a[0], Math.min(a[1], c), a[2], Math.max(a[3], c)];
}
