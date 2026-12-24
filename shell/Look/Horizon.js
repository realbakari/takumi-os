.pragma library
// Where things stand on the Horizon (Sky/Horizon.qml): pure sums, no drawing, so test/horizon can check them.
// Lengths are pixels, `up` and `down` are distances from the line, times are seconds since 1970.

// The hours worth a number between two moments: every three, on the clock's own threes.
function hours(from, end, start) {
    const out = [];
    for (let h = Math.ceil((from - start) / 3600); h <= Math.round((end - start) / 3600); h++) if (h % 3 === 0) out.push(h);
    return out;
}

// Minutes from now to a moment as the two clocks on the line read: 12:15 to 12:25 is ten, whatever the seconds. The
// clock here ticks once a minute, so the seconds since its last tick would make it eleven. Never none: it is still ahead.
function minutesTo(t, now) { return Math.max(1, Math.floor(t / 60) - Math.floor(now / 60)); }

// Whether two boxes {x, w, lo, hi} touch, with `gap` between them.
function touch(a, b, gap) { return a.x < b.x + b.w + gap && b.x < a.x + a.w + gap && a.lo < b.hi + gap / 2 && b.lo < a.hi + gap / 2; }

// The apps standing on the line. items: [{x, w, minutes}]: a stretch's left edge, its width and what it lasted; size is
// an icon's, gap what is kept between two. Each stands over the middle of its own stretch, moved along it only as far
// as its neighbours ask. The longest choose first, and one left without room is null: its stretch is on the line all
// the same, read by pointing at it. Returns left edges in the order given, all between left and right.
function stand(items, size, gap, left, right) {
    const out = items.map(() => null), taken = [];
    const order = items.map((_, i) => i).sort((a, b) => items[b].minutes - items[a].minutes || items[a].x - items[b].x);
    for (const i of order) {
        const it = items[i], ends = [it.x, it.x + it.w - size], from = Math.max(left, Math.min(...ends)), to = Math.min(right - size, Math.max(...ends));
        const mid = Math.max(from, Math.min(to, it.x + (it.w - size) / 2));
        const places = [mid].concat(...taken.map(t => [t - size - gap, t + size + gap]))
            .filter(x => x >= from && x <= to && !taken.some(t => x < t + size + gap && t < x + size + gap))
            .sort((a, b) => Math.abs(a - mid) - Math.abs(b - mid));
        if (places.length) { out[i] = places[0]; taken.push(places[0]); }
    }
    return out;
}

// Labels over the line. items: [{x, w, up, lw, need, ceiling}]: a block's left edge, its width and height, its label's width,
// whether the label must show, and how high it may rise when that is not `ceiling`. Each stands on its own block, from its left edge; when all have tried
// that, one left over may end at its block's right edge instead. One that must show and has no room is raised until it has, on a leader from its block's left edge; one that
// need not is left out (null) and read by pointing at the block. What must show goes first, the last of the day
// before the one ahead of it: words run to the right, so no leader then crosses any. Then the tallest, so a crowded
// day keeps its largest words. Returns [{x, lo, led}] in the order given; led is false when a leader would run through
// the words of one pushed in from the screen's edge, and then there is none.
// When not all that must show can, the soonest keeps its name and a later one is read by pointing at it.
function above(items, lh, gap, right, ceiling, kept) {
    const lay = quiet => place(items, lh, gap, right, ceiling, kept || [], quiet);
    const must = items.map((_, i) => i).filter(i => items[i].need).sort((a, b) => items[a].x - items[b].x);
    let quiet = [], out = lay(quiet);
    for (const i of must) {
        if (out[i] || quiet.includes(i)) continue;
        for (const later of must.slice(must.indexOf(i) + 1).reverse()) {
            if (quiet.includes(later)) continue;
            const next = lay(quiet.concat(later));
            if (next[i] && must.every(k => k === later || !out[k] || next[k])) { quiet = quiet.concat(later); out = next; break; }
        }
    }
    return out;
}
function place(items, lh, gap, right, ceiling, kept, quiet) {
    const out = items.map(() => null);
    const solid = items.map(i => ({ x: i.x, w: i.w, lo: 0, hi: i.up }));
    const placed = [];
    const order = items.map((_, i) => i).sort((a, b) => Number(!!items[b].need) - Number(!!items[a].need) || (items[a].need ? items[b].x - items[a].x : items[b].up - items[a].up));
    for (const pass of [0, 1]) for (const i of order) {
        if (out[i] || (pass && items[i].need) || quiet.includes(i)) continue;
        const it = items[i], roof = it.ceiling ?? ceiling;
        const blocked = box => placed.filter(b => touch(box, b, gap)).concat(solid.filter((b, k) => k !== i && touch(box, b, 0)), kept.filter(b => touch(box, b, 0)));
        const at = x => ({ x: x, w: it.lw, lo: it.up + gap, hi: it.up + gap + lh });
        const from = Math.min(it.x, right - it.lw);
        let box = at(pass ? it.x + it.w - it.lw : from);
        // Ending at its own block it must not stand over another's, or it reads as that one's name.
        const strays = pass && solid.some((b, k) => k !== i && b.w > 1 && b.x < box.x + box.w && box.x < b.x + b.w);
        if (box.x < gap || strays || blocked(box).length) box = null;
        if (!box && it.need) {
            box = at(from);
            for (let hit = blocked(box); hit.length && box.hi <= roof; hit = blocked(box)) {
                box.lo = Math.max(box.lo + 1, Math.min(...hit.map(b => b.hi)) + gap);
                box.hi = box.lo + lh;
            }
        }
        if (!box || box.hi > roof) continue;
        const lead = { x: it.x, w: 1, lo: it.up, hi: box.lo };
        const led = box.lo > it.up + gap && !placed.some(b => b.w > 1 && touch(lead, b, 0));
        placed.push(box);
        if (led) placed.push(lead);
        out[i] = { x: box.x, lo: box.lo, led: led };
    }
    return out;
}

// Notes hanging under the line. items: [{x, w}], oldest first. Each hangs at a depth of its own, its words to the
// right or the left of its leader, chosen so no leader runs through another's words: every order is tried (at most
// four hang, so 384 at most) and the first with the fewest crossings wins, the plain one (oldest deepest, words to
// the right) being tried first. Returns [{down, left}].
function below(items, base, step, height, gap, x0, x1) {
    const n = items.length;
    if (!n) return [];
    let best = null, least = Infinity;
    const cost = (levels, sides) => {
        const boxes = items.map((it, i) => ({ l: sides[i] ? it.x - gap - it.w : it.x + gap, r: sides[i] ? it.x - gap : it.x + gap + it.w, d: base + levels[i] * step }));
        let c = 0;
        for (let i = 0; i < n; i++) {
            if (boxes[i].l < x0 || boxes[i].r > x1) c += 100;
            for (let j = 0; j < n; j++) if (i !== j && items[i].x > boxes[j].l - gap / 2 && items[i].x < boxes[j].r + gap / 2 && boxes[i].d > boxes[j].d - height) c++;
        }
        return c;
    };
    const walk = (levels, rest) => {
        if (!rest.length) {
            for (let m = 0; m < 1 << n; m++) {
                const sides = items.map((_, i) => !!(m >> i & 1)), c = cost(levels, sides);
                if (c < least) { least = c; best = levels.map((l, i) => ({ down: base + l * step, left: sides[i] })); }
                if (!least) return;
            }
            return;
        }
        for (let k = rest.length - 1; k >= 0 && least; k--) walk(levels.concat(rest[k]), rest.filter((_, i) => i !== k));
    };
    walk([], items.map((_, i) => i));
    return best;
}

// The desk noted last at or before a moment, or null when none was: [{t, w}], oldest first.
function deskAt(desks, t) {
    let found = null;
    for (const d of desks) { if (d.t > t + 59) break; found = d; }
    return found;
}
// Whether anything was in front around a moment: a desk noted at eleven says nothing of a computer left at noon.
function busyAt(work, t) { return work.some(w => t >= w.t - 120 && t <= w.end + 120); }

// A desk drawn small: columns side by side, a stack one under another, in a box w wide and h high. Shares of the
// screen can add up to more than one (the strip runs on), and then all of them narrow together.
function miniature(windows, w, h, gap) {
    const cols = [];
    for (const one of windows) {
        const last = cols[cols.length - 1];
        if (last && !one.float && last.col === one.col) last.items.push(one);
        else cols.push({ col: one.float ? NaN : one.col, wide: Math.max(0.2, one.wide || 0.5), items: [one] });
    }
    const total = cols.reduce((n, c) => n + c.wide, 0), scale = (w - gap * (cols.length - 1)) / Math.max(1, total), out = [];
    let x = 0;
    for (const c of cols) {
        const cw = c.wide * scale, ch = (h - gap * (c.items.length - 1)) / c.items.length;
        c.items.forEach((one, i) => out.push(Object.assign({}, one, { x: x, y: i * (ch + gap), w: cw, h: ch })));
        x += cw + gap;
    }
    return out;
}

// ---- Reading over a picture

function linear(c) { return c <= 0.04045 ? c / 12.92 : Math.pow((c + 0.055) / 1.055, 2.4); }
function light(r, g, b) { return 0.2126 * linear(r) + 0.7152 * linear(g) + 0.0722 * linear(b); }
function contrast(a, b) { return (Math.max(a, b) + 0.05) / (Math.min(a, b) + 0.05); }

// How deep the background's haze must lie over a part of a picture for words there to read at 4.5:1, from 0 (none is
// needed) to `most`. pixels: [r, g, b, ...] of that part, 0 to 1. Each spot is asked what it needs and the hardest
// but a tenth decides: a word still reads across one bright window, not across a bright wall. bg and ink are
// [r, g, b]; alpha is the ink's strength.
function haze(pixels, bg, ink, alpha, most, ratio) {
    const needs = [];
    for (let i = 0; i + 2 < pixels.length; i += 3) {
        let need = 0;
        for (; need < most; need += 0.03) {
            const under = [0, 1, 2].map(k => pixels[i + k] * (1 - need) + bg[k] * need);
            const word = under.map((c, k) => c * (1 - alpha) + ink[k] * alpha);
            if (contrast(light(under[0], under[1], under[2]), light(word[0], word[1], word[2])) >= (ratio || 4.5)) break;
        }
        needs.push(Math.min(most, need));
    }
    needs.sort((a, b) => a - b);
    return needs.length ? needs[Math.ceil(needs.length * 0.9) - 1] : 0;
}

// Whether a strip of a picture holds a bright line of its own: px is {r, g, b, a} 0 to 255, row by row, the day's line
// at half its height. The brightest row near the middle is weighed against the strip's two edges.
function ridged(px, w, rows) {
    const row = j => { let n = 0; for (let i = 0; i < w; i++) { const k = 4 * (j * w + i); n += 0.3 * px[k] + 0.59 * px[k + 1] + 0.11 * px[k + 2]; } return n / w / 255; };
    let top = 0;
    for (let j = Math.floor(rows / 4); j < Math.ceil(rows * 3 / 4); j++) top = Math.max(top, row(j));
    return rows > 3 && top - Math.max(row(0), row(rows - 1)) > 0.12;
}

// A window's title without what the line under it says already: the app's name at its end, and a folder in brackets.
function bare(title, name) {
    let t = String(title || "").trim();
    const cut = t.match(/^(.*\S)\s+[-\u2013\u2014]\s+([^-\u2013\u2014]+)$/);
    if (cut && name && cut[2].toLowerCase().endsWith(name.toLowerCase())) t = cut[1];
    return t.replace(/\s+\((~|\/)[^()]*\)$/, "");
}

// A change made for you, by when it ran and what, and who made it (takumi earlier horizon's names; Ask is a word,
// said by who draws it).
function keyOf(c) { return c.t + "|" + c.ran; }
function who(name) { return ({ hands: "Hands", claude: "Claude", codex: "Codex", opencode: "OpenCode" })[name] || name; }

if (typeof module !== "undefined") module.exports = { keyOf, who, hours, minutesTo, stand, touch, above, below, deskAt, busyAt, miniature, haze, ridged, bare, light, contrast };
