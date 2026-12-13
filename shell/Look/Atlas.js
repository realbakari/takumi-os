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

if (typeof module !== "undefined") module.exports = { rows, minute, stamp };
