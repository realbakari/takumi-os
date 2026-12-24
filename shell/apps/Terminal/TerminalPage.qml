// A terminal window's tabs, each a tree of panes (TermPane) and splits (Split). It keeps which pane has the keys,
// names each tab by what runs in it or its folder, and reads the window's sentence off the pane in front:
// "5 commands · 1 failed · make running". The keys are in docs/terminal.md.
import QtQuick
import Quickshell
import "../Look"
import "Ink.js" as Ink

Item {
    id: page
    property bool windowActive: true
    property var tabs: []               // the tabs' holders, in order
    property Item tab: null             // the tab in front
    readonly property Item pane: tab ? tab.current : null
    property int made: 0
    signal empty()                      // the last tab closed: the window goes
    signal newWindow(string dir)
    onWindowActiveChanged: if (windowActive && tab) tab.waiting = false

    readonly property var blocks: pane ? pane.session.blocks : []
    readonly property var done: blocks.filter(b => !b.running && b.exit >= 0 && b.command !== "")
    readonly property int failed: done.filter(b => b.exit > 0).length
    readonly property string sentence: {
        if (!pane) return "";
        const parts = [];
        if (pane.session.cwd !== "") parts.push(Ink.home(pane.session.cwd, Quickshell.env("HOME")) + (pane.session.branch !== "" ? "  " + pane.session.branch : ""));
        if (!pane.session.marked) {
            const said = parts.length ? parts.join(" · ") : pane.session.title;
            return said === pane.label ? "" : said;     // its tab says that already
        }
        parts.push(Words.n(done.length, "{n} command", "{n} commands"));
        if (failed) parts.push(Words.n(failed, "{n} failed", "{n} failed"));
        if (pane.session.busy) parts.push(Words.tr("{command} running", { command: pane.session.running }));
        return parts.join(" · ");
    }

    Component {
        id: holderKind
        Item {
            id: holder
            property int tabId: 0
            property Item root: null
            property Item current: null
            property bool waiting: false      // something in it asked for you while you were elsewhere
            anchors.fill: parent
            visible: page.tab === holder
            function fit() { if (root) { root.x = 0; root.y = 0; root.width = width; root.height = height; } }
            onRootChanged: fit()
            onWidthChanged: fit()
            onHeightChanged: fit()
        }
    }
    Component { id: paneKind; TermPane {} }
    Component { id: splitKind; Split {} }

    Item { id: deck; anchors.fill: parent }

    function makePane(parentItem, holder, dir, run, mode) {
        const p = paneKind.createObject(parentItem, { startIn: dir || "", run: run || [], mode: mode || "" });
        p.windowActive = Qt.binding(() => page.windowActive);
        p.current = Qt.binding(() => page.tab === holder && holder.current === p);
        p.framed = Qt.binding(() => holder.root !== p);
        p.view.fontSize = Qt.binding(() => Style.body + page.zoomSteps);
        p.ended.connect(() => page.remove(p));
        p.leave.connect(() => page.remove(p));
        p.focusedByPointer.connect(() => { holder.current = p; });
        p.asked.connect(() => { if (!(page.tab === holder && page.windowActive)) holder.waiting = true; });
        return p;
    }

    function newTab(dir, run, mode) {
        const h = holderKind.createObject(deck, { tabId: ++made });
        const p = makePane(h, h, dir, run, mode);
        h.root = p;
        h.current = p;
        tabs = tabs.concat([h]);
        show(h);
    }
    function focusCurrent() {
        if (pane && !pane.closing) pane.focusScreen();
    }
    function show(h) {
        tab = h;
        if (h && windowActive) h.waiting = false;
        if (h && h.current) Qt.callLater(focusCurrent);
    }
    function holderOf(item) { let i = item; while (i && i.tabId === undefined) i = i.parent; return i; }
    function panesOf(node) { return !node ? [] : node.isSplit ? panesOf(node.first).concat(panesOf(node.second)) : [node]; }

    function split(across) {
        const p = pane;
        if (!p) return;
        const h = tab, at = p.parent;
        const s = splitKind.createObject(at, { across: across });
        if (at === h) h.root = s; else if (at.first === p) at.first = s; else at.second = s;
        p.parent = s;
        const q = makePane(s, h, page.folderOf(p), []);
        s.first = p;
        s.second = q;
        h.current = q;
        Qt.callLater(focusCurrent);
    }

    // A pane goes: its partner takes the split's place; the last pane takes its tab; the last tab, the window.
    function remove(p) {
        const h = holderOf(p);
        if (!h) return;
        const at = p.parent;
        if (at === h) {
            const i = tabs.indexOf(h);
            tabs = tabs.filter(t => t !== h);
            if (tab === h) show(tabs.length ? tabs[Math.min(i, tabs.length - 1)] : null);
            h.destroy();
            if (!tabs.length) page.empty();
            return;
        }
        const other = at.first === p ? at.second : at.first;
        const up = at.parent;
        other.parent = up;
        if (up === h) h.root = other; else if (up.first === at) up.first = other; else up.second = other;
        at.first = null; at.second = null;
        p.destroy();
        at.destroy();
        // A background job finishing in a sibling split must not steal the cursor.
        if (h.current === p) {
            h.current = panesOf(other)[0];
            if (tab === h) Qt.callLater(focusCurrent);
        }
    }

    function closePane() { if (pane) pane.askClose(); }
    function step(by) {
        if (tabs.length < 2) return;
        show(tabs[(tabs.indexOf(tab) + by + tabs.length) % tabs.length]);
    }
    // To the pane whose middle lies nearest in that direction.
    function move(dx, dy) {
        if (!tab || !pane) return;
        const centre = q => { const m = q.mapToItem(tab, q.width / 2, q.height / 2); return m; };
        const from = centre(pane);
        let best = null, bestScore = Infinity;
        for (const q of panesOf(tab.root)) {
            if (q === pane) continue;
            const c = centre(q), ax = c.x - from.x, ay = c.y - from.y;
            const along = ax * dx + ay * dy;
            if (along <= 0) continue;
            const score = along + 2 * Math.abs(ax * dy - ay * dx);
            if (score < bestScore) { bestScore = score; best = q; }
        }
        if (best) { tab.current = best; best.focusScreen(); }
    }
    // A tab's ×: if something runs in it, it is shown and its pane asks; otherwise its panes go.
    function closeTab(h) {
        for (const q of panesOf(h.root)) if (q.session.alive && (q.session.busy || (q.mode !== "sandbox" && q.session.hasChildren()))) { show(h); h.current = q; q.askClose(); return; }
        for (const q of panesOf(h.root)) q.leave();
    }
    // Closing the window: if something runs in any pane, the pane in front asks first.
    function busyPane() { for (const h of tabs) for (const q of panesOf(h.root)) if (q.session.alive && (q.session.busy || (q.mode !== "sandbox" && q.session.hasChildren()))) return { h: h, q: q }; return null; }

    // The keys. Ctrl+Shift so a program in the terminal keeps every plain Ctrl key.
    Shortcut { sequence: "Ctrl+Shift+T"; onActivated: page.newTab(page.folderOf(page.pane), []) }
    Shortcut { sequence: "Ctrl+Shift+X"; onActivated: page.newTab("", [], "scratch") }
    Shortcut { sequence: "Ctrl+Shift+B"; onActivated: page.newTab("", [], "sandbox") }
    Shortcut { sequence: "Ctrl+Shift+N"; onActivated: page.newWindow(page.folderOf(page.pane)) }
    // Where a new shell beside this one starts: its folder, except from a sandbox, whose folder the sandbox could
    // have filled with anything (a .git that runs a command): those start at home.
    function folderOf(p) { return p && p.mode !== "sandbox" ? p.session.cwd : ""; }
    Shortcut { sequence: "Ctrl+Shift+W"; onActivated: page.closePane() }
    Shortcut { sequence: "Ctrl+Shift+D"; onActivated: page.split(true) }
    Shortcut { sequence: "Ctrl+Shift+E"; onActivated: page.split(false) }
    Shortcut { sequences: ["Ctrl+Tab", "Ctrl+PgDown"]; onActivated: page.step(1) }
    Shortcut { sequences: ["Ctrl+Shift+Tab", "Ctrl+Shift+Backtab", "Ctrl+PgUp"]; onActivated: page.step(-1) }
    Shortcut { sequence: "Ctrl+Shift+Left"; onActivated: page.move(-1, 0) }
    Shortcut { sequence: "Ctrl+Shift+Right"; onActivated: page.move(1, 0) }
    Shortcut { sequence: "Ctrl+Shift+Up"; onActivated: if (page.pane) page.pane.jump(-1) }
    Shortcut { sequence: "Ctrl+Shift+Down"; onActivated: if (page.pane) page.pane.jump(1) }
    Shortcut { sequence: "Alt+Shift+Up"; onActivated: page.move(0, -1) }
    Shortcut { sequence: "Alt+Shift+Down"; onActivated: page.move(0, 1) }
    Shortcut { sequence: "Ctrl+Shift+F"; onActivated: if (page.pane) page.pane.openSearch() }
    Shortcut { sequences: ["Ctrl+=", "Ctrl++", "Ctrl+Shift+="]; onActivated: page.zoom(1) }
    Shortcut { sequence: "Ctrl+-"; onActivated: page.zoom(-1) }
    Shortcut { sequence: "Ctrl+0"; onActivated: page.zoom(0) }
    Shortcut { sequence: "Ctrl+Shift+A"; onActivated: if (page.pane) page.pane.view.selectAll() }

    // Text size, for every pane of the window at once; 0 puts the shell's size back.
    property int zoomSteps: 0
    function zoom(by) { zoomSteps = by === 0 ? 0 : Math.max(Sizes.minFont - Style.body, Math.min(Sizes.maxFont - Style.body, zoomSteps + by)); }
}
