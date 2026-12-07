.pragma library
// The strip as the Core at rest shows it (shell/Core/Rest.qml): one mark per column of a workspace, left to
// right, then the windows floating over it. Plain JavaScript, so test/logic.js runs the same code under node.

// windows: niri's Window objects. ws: the workspace shown (niri's Workspace, with active_window_id).
// A column is named by the window niri shows for it: the workspace's current window when it is in that column,
// else the column's first. The current window counts only while it still exists: niri can name a window in
// active_window_id a moment after it closed (WorkspaceActiveWindowChanged comes on its own), and a closed
// window must never stay marked or named.
function marks(windows, ws) {
    if (!ws) return [];
    const mine = (windows || []).filter(w => w && w.workspace_id === ws.id);
    const current = mine.some(w => w.id === ws.active_window_id) ? ws.active_window_id : null;
    const cols = {};
    const floating = [];
    for (const w of mine) {
        if (w.is_floating) {
            floating.push({ key: "f" + w.id, index: Infinity, windowId: w.id, appId: w.app_id || "", title: w.title || "",
                            focused: w.id === current, floating: true, count: 1, ids: [w.id] });
            continue;
        }
        const pos = w.layout && w.layout.pos_in_scrolling_layout, c = pos ? pos[0] : 0, row = pos ? pos[1] : 0;
        const col = cols[c] || (cols[c] = { key: "c" + c, index: c, windows: [] });
        col.windows.push({ w: w, row: row });
    }
    const out = Object.keys(cols).map(k => cols[k]).sort((a, b) => a.index - b.index).map(col => {
        const ws_ = col.windows.sort((a, b) => a.row - b.row).map(x => x.w);
        const shown = ws_.find(w => w.id === current) || ws_[0];
        return { key: col.key, index: col.index, windowId: shown.id, appId: shown.app_id || "", title: shown.title || "",
                 focused: shown.id === current, floating: false, count: ws_.length, ids: ws_.map(w => w.id) };
    });
    return out.concat(floating.sort((a, b) => a.windowId - b.windowId));
}

// More marks than room: a run of `room` of them that holds the current one, as near the middle as the ends
// allow, and how many are left out on each side.
function span(marks, room) {
    const n = (marks || []).length, r = Math.max(1, room);
    if (n <= r) return { first: 0, last: n, before: 0, after: 0 };
    const at = Math.max(0, marks.findIndex(m => m.focused));
    const first = Math.max(0, Math.min(n - r, at - Math.floor((r - 1) / 2)));
    return { first: first, last: first + r, before: first, after: n - first - r };
}

// Where a window can go: every other workspace on its screen, by name when it has one, else by its number;
// niri always keeps one empty workspace at the end, which is "New".
function destinations(workspaces, output, currentId) {
    const on = (workspaces || []).filter(w => w.output === output).sort((a, b) => a.idx - b.idx);
    const last = on.length ? on[on.length - 1] : null;
    return on.filter(w => w.id !== currentId).map(w => ({
        id: w.id, ref: w.name ? String(w.name) : String(w.idx),
        label: w.name ? String(w.name) : w === last && w.active_window_id == null ? "New" : String(w.idx)
    }));
}

if (typeof module !== "undefined") module.exports = { marks: marks, span: span, destinations: destinations };
