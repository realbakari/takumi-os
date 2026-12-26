.pragma library
// Stable workspace and window IDs survive changes of title, focus and display index.
// Proportional schematic, including stacked tiles. Floating windows are
// identified separately on the cards. No pixel buffer leaves the compositor.
function diagram(live) {
    const cols = [];
    for (const w of live) {
        if (w.is_floating) continue;
        const index = w.layout?.pos_in_scrolling_layout?.[0] ?? ("w" + w.id);
        let col = cols[cols.length - 1];
        if (!col || col.index !== index) {
            col = {index, width: 0, height: 0, tiles: []};
            cols.push(col);
        }
        const size = w.layout?.tile_size || [1,1];
        col.width = Math.max(1, col.width, size[0]);
        const h = Math.max(1, size[1]);
        col.tiles.push({id: w.id, y: col.height, h});
        col.height += h;
    }
    const total = cols.reduce((n,c) => n + c.width, 0), result = [];
    let x = 0;
    for (const c of cols) {
        for (const t of c.tiles) result.push({id:t.id, x:x/total, y:t.y/c.height, w:c.width/total, h:t.h/c.height});
        x += c.width;
    }
    return result;
}

function rows(spaces, windows, hidden, moving) {
    const parked = new Set(hidden);
    const result = [];
    for (const ws of spaces) {
        if (moving && ws.id === moving.home) continue;
        const all = windows.filter(w => w.workspace_id === ws.id);
        const live = all.filter(w => !parked.has(w.id));
        if (all.length && !live.length && !ws.is_active) continue;
        const pos = w => w.layout?.pos_in_scrolling_layout || [Infinity, w.id];
        live.sort((a,b) => Number(!!a.is_floating) - Number(!!b.is_floating)
            || pos(a)[0] - pos(b)[0] || pos(a)[1] - pos(b)[1] || a.id - b.id);
        const tiles = live.map((w,i) => ({
            id: w.id, app: w.app_id, title: w.title, floating: !!w.is_floating,
            stacked: i > 0 && !w.is_floating && pos(w)[0] !== Infinity && pos(w)[0] === pos(live[i-1])[0],
            current: w.id === ws.active_window_id
        }));
        result.push({ id: ws.id, idx: ws.idx, name: ws.name, current: ws.is_active, tiles, layout: diagram(live),
            fresh: !ws.name && !all.length && !ws.is_active && ws === spaces[spaces.length - 1] });
    }
    return result;
}

function minute(fraction, now) {
    return Math.max(0, Math.min(now, Math.round(fraction * 1440)));
}

function stamp(m) {
    return String(Math.floor(m / 60)).padStart(2, "0") + ":" + String(m % 60).padStart(2, "0");
}

// Typing in the map finds a window: every word typed starts a word of the app's name or the window's title. The rows keep
// only what fits, and best is the one Enter goes to: a name that starts with what was typed before a title that holds
// it, and of two alike not the one you are in. words: tile -> [name, title].
function found(rows, query, words) {
    const out = [];
    let best = null, most = 0;
    for (const r of rows) {
        const tiles = r.tiles.filter(t => {
            const said = hit(query, words(t)), score = said - (r.current && t.current ? 0.5 : 0);
            if (said && score > most) { most = score; best = { space: r.id, window: t.id }; }
            return said > 0;
        });
        if (tiles.length) out.push(Object.assign({}, r, { tiles: tiles }));
    }
    return { rows: out, best: best, count: out.reduce((n, r) => n + r.tiles.length, 0) };
}
// How well what was typed names a window: 4 its app from the start, 3 its app, 2 anything else said of it, 0 not at all.
// said: the app's name first, then its title, and what more there is (Core/Switcher.qml adds its place and its agent).
function hit(query, said) {
    const fold = s => String(s ?? "").toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, "");
    const typed = fold(query).split(/\s+/).filter(w => w), all = said.map(fold), name = all[0];
    const starts = (hay, w) => { for (let i = hay.indexOf(w); i >= 0; i = hay.indexOf(w, i + 1)) if (i === 0 || !/[\p{L}\p{N}]/u.test(hay[i - 1]) || /[^\u0000-\u024f]/.test(w)) return true; return false; };
    if (!typed.length || !typed.every(w => all.some(x => starts(x, w)))) return 0;
    return name.startsWith(typed.join(" ")) ? 4 : typed.every(w => starts(name, w)) ? 3 : 2;
}

if (typeof module !== "undefined") module.exports = { rows, found, hit, minute, stamp };
