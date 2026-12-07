.pragma library
// Where a screen dropped on the Display deck's map comes to rest: against the nearest side of another screen,
// sharing at least a quarter of the shorter edge, lined up with its edges or centre when within that quarter.
// The same rule as display_place in lib/display.sh, which takumi display arrange at applies; test/display
// holds the two to the same answers. Coordinates are niri's logical ones; a screen is {name, x, y, w, h}.

function along(p, s, l, mine) {
    const m = Math.floor(Math.min(l, mine) / 4);
    let t = m, best = p;
    for (const c of [s, s + l - mine, s + Math.floor((l - mine) / 2)]) {
        const d = Math.abs(p - c);
        if (d <= t) { t = d; best = c; }
    }
    return Math.min(Math.max(best, s - mine + m), s + l - m);
}

// place(screens, name, x, y): {x, y, side, by} or null when nothing is free.
function place(screens, name, px, py) {
    const me = screens.find(s => s.name === name);
    if (!me) return null;
    const w = me.w, h = me.h, others = screens.filter(s => s.name !== name);
    const free = (x, y) => others.every(o => !(x < o.x + o.w && o.x < x + w && y < o.y + o.h && o.y < y + h));
    let best = null, bd = 0;
    const tryAt = (x, y, side, o) => {
        if (!free(x, y)) return;
        const d = (x - px) * (x - px) + (y - py) * (y - py);
        if (best === null || d < bd) { best = { x: x, y: y, side: side, by: o.name }; bd = d; }
    };
    for (const o of others) {
        tryAt(o.x + o.w, along(py, o.y, o.h, h), "right", o);
        tryAt(o.x - w,   along(py, o.y, o.h, h), "left", o);
        tryAt(along(px, o.x, o.w, w), o.y + o.h, "below", o);
        tryAt(along(px, o.x, o.w, w), o.y - h,   "above", o);
    }
    return best;
}
