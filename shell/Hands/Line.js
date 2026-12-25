.pragma library
// The one line Hands draws (docs/hands.md, "What it shows you"): where it runs and how far it has come, as plain
// numbers. It leaves your words in the Core and comes to lie under the thing they mean; there it fills, and what is not
// filled yet is the time you have left. Boxes are {x, y, w, h} in the output's logical pixels, points {x, y}. Drawn by
// Hands/Line.qml and Hands/Rule.qml, tested by test/hands-line.js.

const LEAST = 28;         // no line is shorter, however small the thing
const APART = 6;          // between Takumi's part of a line that waits for you and yours

// Where a line under a thing runs: just under its letters, as it does in the Core, or just clear of its own shape. The
// engine reckons the lines that join words to things from the same place (lib/hands/show.py, under()).
function under(hold) {
    return hold.point ? hold.y + hold.h / 2 + 14 : hold.own ? hold.y + hold.h + 4 : hold.y + hold.h / 2 + 13;
}

// The line under a thing: as long as its words or its shape, and on under the words that finish its name.
// {x0, x1, y: all of it, own0, own1: the part that is the thing's, side: where the finishing words are, or ""}
function rule(hold, tail) {
    const spare = Math.max(0, LEAST - hold.w) / 2, x0 = hold.x - spare, x1 = hold.x + hold.w + spare;
    const before = !!tail && tail.side === "before", after = !!tail && !before;
    return { x0: before ? Math.min(x0, tail.x - tail.w) : x0, x1: after ? Math.max(x1, tail.x + tail.w) : x1, y: under(hold),
             own0: x0, own1: x1, side: before ? "left" : after ? "right" : "" };
}

// Where the line comes in: at the end the finishing words are on, else at either. {x, y, way: 1 on to the right, -1 left}
function doors(r) {
    const right = { x: r.x1, y: r.y, way: -1 }, left = { x: r.x0, y: r.y, way: 1 };
    return r.side === "right" ? [right] : r.side === "left" ? [left] : [right, left];
}

// The parts of a line that waits for you: Takumi's, which is drawn, and yours, which is left for you to finish. Where no
// words stand beside the thing, the line stops on its way under it. [[from, to], [from, to]], from the end it came in at
function shares(r, way) {
    if (r.side === "right") return [[r.x1, r.own1 + APART], [r.own1, r.own0]];
    if (r.side === "left") return [[r.x0, r.own0 - APART], [r.own0, r.own1]];
    const stop = r.x0 + (r.x1 - r.x0) * (way > 0 ? 0.6 : 0.4), half = way * APART / 2;
    return way > 0 ? [[r.x0, stop - half], [stop + half, r.x1]] : [[r.x1, stop - half], [stop + half, r.x0]];
}

// --- The way there ---

function point(c, t) {
    const s = 1 - t, a = s * s * s, b = 3 * s * s * t, d = 3 * s * t * t, e = t * t * t;
    return { x: a * c[0].x + b * c[1].x + d * c[2].x + e * c[3].x, y: a * c[0].y + b * c[1].y + d * c[2].y + e * c[3].y };
}
// A curve as points no further apart than a few pixels: [{x, y, s}], s the length up to there.
function walk(c, steps) {
    const out = [], n = steps || 48;
    let s = 0, last = null;
    for (let i = 0; i <= n; i++) {
        const p = point(c, i / n);
        if (last) s += Math.hypot(p.x - last.x, p.y - last.y);
        last = { x: p.x, y: p.y, s: s };
        out.push(last);
    }
    return out;
}
function lengthOf(path) { return path.length ? path[path.length - 1].s : 0; }

// Whether something is at a place of the screen, from the engine's map (ground.map): {cols, rows, bits: a hex digit
// for four cells}.
function busy(map, x, y, width, height) {
    if (!map || !map.bits) return false;
    const c = Math.floor(x / width * map.cols), r = Math.floor(y / height * map.rows);
    if (c < 0 || r < 0 || c >= map.cols || r >= map.rows) return false;
    const i = r * map.cols + c;
    return (parseInt(map.bits[i >> 2], 16) >> (3 - (i & 3)) & 1) === 1;
}

const REACH = [0.2, 0.32, 0.44, 0.7];     // how far it goes on level at either end, against the height it has to cover

// The way from your words to a thing: one stroke, level at both ends, that turns one way only where it can and has the
// least under it. `starts` are the places it may leave from and `ends` where it may come in ({x, y, way}); `avoid` are
// boxes it goes round: the words drawn now, and the thing itself. -> {cost, curve, length, end}
function way(starts, ends, map, width, height, avoid) {
    const near = (avoid || []).map(b => ({ x0: b.x - 10, y0: b.y - 6, x1: b.x + b.w + 10, y1: b.y + b.h + 6 }));
    let best = null;
    for (const d of ends) for (const s of starts) {
        const tall = Math.abs(d.y - s.y), wide = Math.abs(d.x - s.x);
        const reach = k => Math.max(24, k * tall, tall < 80 ? 0.3 * wide : 0);
        for (const k of REACH) for (const j of REACH) {
            const c = [{ x: s.x, y: s.y }, { x: s.x + s.way * reach(k), y: s.y }, { x: d.x - d.way * reach(j), y: d.y }, { x: d.x, y: d.y }];
            const path = walk(c);
            let cost = lengthOf(path) / 60 + (s.way === d.way ? 2 : 0);
            for (const p of path) {
                if (p.x < 6 || p.x > width - 6) cost += 40;
                if (busy(map, p.x, p.y, width, height)) cost += 1;
                if (near.some(b => p.x > b.x0 && p.x < b.x1 && p.y > b.y0 && p.y < b.y1)) cost += 12;
            }
            if (!best || cost < best.cost - 0.01) best = { cost: cost, curve: c, length: lengthOf(path), end: d };
        }
    }
    return best;
}

// --- How far it has come ---

const TRAIL = 180, GONE = 240;        // how much of the way is seen behind the line's end, and how soon it is gone once there

// The time the way takes of the time there is: 167 to 333 ms by its length, and never more than two fifths of it, so
// that the most of it is the line filling, which is what tells you how long you have.
function travel(length, ms) { return length < 1 ? 0 : Math.min(167 + 166 * Math.min(1, length / 700), 0.4 * ms); }

// Where the line is after `t` of `ms`: {way: 0 to 1, its end along the way; from: where on the way it is still seen from;
// fill: 0 to 1 along the thing}. It leaves quickly, slows to the pace of the filling and keeps that, so it never stops
// between the two; the filling is even, because it is time.
function head(t, ms, length, long) {
    const tw = travel(length, ms), trail = Math.min(1, TRAIL / Math.max(1, length));
    if (t >= tw) {
        const u = Math.min(1, (t - tw) / GONE);
        return { way: 1, from: length < 1 ? 1 : 1 - trail * Math.pow(1 - u, 2), fill: t >= ms ? 1 : (t - tw) / Math.max(1, ms - tw) };
    }
    const pace = long / Math.max(1, ms - tw);
    const a = Math.min(1, pace * tw / Math.max(1, length)), u = Math.max(0, t) / tw;
    const w = a * u + (1 - a) * (1 - Math.pow(1 - u, 3));
    return { way: w, from: Math.max(0, w - trail), fill: 0 };
}

// --- Its colour ---

function light(c) { const f = v => v <= 0.04045 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4); return 0.2126 * f(c[0]) + 0.7152 * f(c[1]) + 0.0722 * f(c[2]); }
function contrast(a, b) { const x = light(a), y = light(b); return (Math.max(x, y) + 0.05) / (Math.min(x, y) + 0.05); }
// A colour that reads on what is behind it: itself where it does, else moved toward black over something light and
// toward white over something dark, no further than it must. Hands draws over other people's windows, so what is behind
// is not the theme's page: a dark window in a light theme, a white web page in a dark one. All are [r, g, b], 0 to 1.
function fit(c, behind, ratio) {
    if (contrast(c, behind) >= ratio) return c;
    const to = light(behind) > 0.18 ? 0 : 1;
    for (let i = 1; i <= 20; i++) {
        const m = c.map(v => v + (to - v) * i / 20);
        if (contrast(m, behind) >= ratio) return m;
    }
    return [to, to, to];
}

// --- Whose words ---

function plain(s) { return String(s).toLowerCase().replace(/’/g, "'"); }

// Where some of your words stand in what you asked: {from, to}, or null when they are not in it. Spaces and capitals
// may differ, as an engine copies them.
function within(asked, words) {
    const want = plain(words).trim().replace(/[\s.,!?;:…]+$/, "").split(/\s+/).filter(w => w).map(w => w.replace(/[.*+?^${}()|[\]\\\/]/g, "\\$&")).join("\\s+");
    if (!want) return null;
    const text = plain(asked);
    if (text.length !== String(asked).length) return null;     // a letter whose small form is longer: places would be off
    const m = new RegExp(want, "u").exec(text);
    return m ? { from: m.index, to: m.index + m[0].length } : null;
}

// Your sentence in pieces: [{from, to, state}], state done, now or next. `parts` are its parts and `at` the one under way
// (their number once all of it is done); `serves` the words the act under way is about, which are the ones underlined
// while it lasts. Where the parts are not found in it, all of it is what is under way.
function pieces(asked, parts, at, serves) {
    const whole = String(asked || "").length;
    if (!whole) return [];
    const all = (parts || []).map(p => within(asked, p));
    let found = [];
    for (let i = 0; i < all.length; i++)
        if (all[i] && !found.some(f => f.from < all[i].to && all[i].from < f.to))
            found.push({ from: all[i].from, to: all[i].to, state: i < at ? "done" : i === at ? "now" : "next" });
    const over = parts && parts.length > 0 && at >= parts.length;
    if (!found.length || (!over && !found.some(f => f.state === "now"))) found = [{ from: 0, to: whole, state: over ? "done" : "now" }];
    const s = over || !serves ? null : within(asked, serves);
    if (s) {
        found = found.filter(f => f.state === "done" && (f.to <= s.from || f.from >= s.to));
        found.push({ from: s.from, to: s.to, state: "now" });
    }
    return found.sort((a, b) => a.from - b.from);
}

// As much of a sentence as its room holds, the words under way always among it: cut between words, never through one,
// with "…" for what is left out. `all` are its pieces ({text, state}); measure() says how wide a text is. It is read from
// its start for as long as the words under way are then in view; past that, from them on.
function seen(all, room, measure) {
    const wide = s => s === "" ? 0 : measure(s);
    if (wide(all.map(p => p.text).join("")) <= room) return all;
    const words = [];
    for (const p of all)
        for (const m of p.text.match(/\s*[\u3000-\u30ff\u3400-\u9fff\uff00-\uffef]|\s*[^\s\u3000-\u30ff\u3400-\u9fff\uff00-\uffef]+|\s+$/g) ?? [])
            words.push({ text: m, state: p.state });
    const told = (i, j) => (i > 0 ? "… " : "") + words.slice(i, j).map(w => w.text).join("").replace(i > 0 ? /^\s+/ : /^/, "") + (j < words.length ? "…" : "");
    const fits = (i, j) => wide(told(i, j)) <= room;
    const a = Math.max(0, words.findIndex(w => w.state === "now")), b = a + words.slice(a).filter(w => w.state === "now").length;
    let i = 0, j = Math.max(b, 1);
    if (!fits(i, j)) { i = a; j = a + 1; while (j < b && fits(i, j + 1)) j++; }
    if (j >= b) {
        while (j < words.length && fits(i, j + 1)) j++;
        while (i > 0 && fits(i - 1, j)) i--;
        while (i > 0 && i < a && !/[\p{L}\p{N}]/u.test(words[i].text)) i++;      // not from a comma on
    }
    const out = i > 0 ? [{ text: "… ", state: "" }] : [];
    words.slice(i, j).forEach((w, k) => {
        const last = out[out.length - 1], text = k === 0 && i > 0 ? w.text.replace(/^\s+/, "") : w.text;
        if (last && last.state === w.state && k > 0) last.text += text; else out.push({ text: text, state: w.state });
    });
    if (j < words.length) {
        const last = out[out.length - 1];
        last.text = last.text.replace(/[\s,;:.、，]+$/, "");
        out.push({ text: "…", state: "" });
    }
    return out.filter(p => p.text !== "");
}

if (typeof module !== "undefined") module.exports = { under, rule, doors, shares, point, walk, lengthOf, busy, way, travel, head, contrast, fit, within, pieces, seen };
