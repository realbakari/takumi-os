// The sheet: every cell of the open table on ruled lines, the columns named above and the rows counted at the left. Once
// the headings have gone out of sight upwards the columns are named by them. One line takes the keys all the time: at rest
// it is not seen and the arrows move the choice; a letter typed begins a cell in place, so words that are put together
// (accents, Japanese) begin right too. Nothing here is animated: a sheet is worked in by the second. What a key means
// beside the arrows is GridPage's. See docs/grid.md, The keys.
import QtQuick
import "../Look"
import "../Parts"
import "Moves.js" as Moves

FocusScope {
    id: sheet
    property GridModel store
    property var shown: w => w
    // Where you are, and how far the choice reaches from there; more, chosen with Ctrl beside it.
    property int row: 0
    property int col: 0
    property int endRow: 0
    property int endCol: 0
    property var more: []
    property var inside: null                   // a choice Return and Tab go round in: it stays while where you are moves
    readonly property var area: inside !== null ? inside : Moves.areaOf(row, col, endRow, endCol)
    readonly property var areas: more.concat([area])
    readonly property bool single: inside === null && more.length === 0 && row === endRow && col === endCol
    property int tabbedFrom: -1                 // the column a run of Tab began in: Return goes back under it
    property var reads: []                      // what the formula you are at reads
    property var found: []                      // cells with the words looked for
    // The line being typed
    property bool editing: false
    property bool swift: false                  // begun by typing over the cell: the arrows end it
    property var draft: null                    // areas, offers, call: what the engine makes of it so far
    property var pointing: null                 // the choice a formula is being pointed at: { from, to, r, c, r2, c2 }
    readonly property string text: line.text
    readonly property int caret: line.cursorPosition
    signal keyed(var event)                     // a key that is not the sheet's own
    signal asked(real x, real y, bool fromKeys) // the menu, at a point of the sheet
    signal moved()                              // the choice is another
    onEditingChanged: if (!editing) offers.offers = []

    // --- What a cell needs to know ---
    function seen(r, c, turn) { const w = store.waiting; return w !== null && w.key === r + "," + c ? (w.t === "" ? undefined : { t: w.t, k: "t" }) : store.at(r, c); }
    function numbersUnder(c, turn) { const v = store.at(1, c); return v !== undefined && v.k === "n"; }
    function tint(name) { return name === "violet" ? Theme.magenta : Theme[name] ?? Theme.foreground; }
    // Letters in a colour stay readable: the colour part of the way to the ink, further on a light ground.
    function ink(name) { const c = tint(name), f = Theme.foreground, k = Theme.mode === "light" ? 0.5 : 0.75, l = 1 - k; return Qt.rgba(c.r * k + f.r * l, c.g * k + f.g * l, c.b * k + f.b * l, 1); }
    function wide(text) { return size.advanceWidth(text); }
    // A number too long for its column gives up decimals, then shows that it is there and no digits: never a part of one.
    function fitted(it, room) {
        if (wide(it.t) <= room) return it.t;
        if (it.v !== undefined) for (let places = 6; places >= 0; places--) { const s = Words.figure(it.v, places); if (wide(s) <= room) return s; }
        return "\u00b7\u00b7\u00b7";
    }
    // How far words run on over the empty cells at their right.
    function roomFor(r, c, need, turn) {
        let end = c + 1;
        while (end < xs.length - 1 && xs[end] - xs[c] < need && !store.filled(r, end) && !(store.waiting !== null && store.waiting.key === r + "," + end)) end++;
        return Math.min(need, xs[end] - xs[c]);
    }
    FontMetrics { id: size; font.family: Style.uiFamily; font.pixelSize: Sizes.text; font.weight: Font.Medium; font.features: { "tnum": 1 } }

    // --- Where everything is ---
    readonly property int rows: Math.min(Moves.ROWS, Math.max(100, (store.info.rows ?? 0) + Sizes.spare, Math.min(Moves.ROWS - 1, Math.max(row, endRow === Moves.ROWS - 1 ? 0 : endRow)) + Sizes.spare))
    readonly property int columns: Math.min(Moves.COLS, Math.max(26, (store.info.cols ?? 0) + Sizes.spareColumns, Math.max(col, endCol === Moves.COLS - 1 ? 0 : endCol) + Sizes.spareColumns))
    property var pulled: null                   // a column being widened: { c, w }
    readonly property var xs: {
        const w = Object.assign({}, store.info.widths ?? {});
        if (pulled !== null) w[pulled.c] = pulled.w;
        return Moves.starts(w, columns, Sizes.column, Style.fontScale);
    }
    function boxOf(a) {
        const l = Math.min(a[1], columns - 1), r = Math.min(a[3], columns - 1), t = Math.min(a[0], rows - 1), b = Math.min(a[2], rows - 1);
        return Qt.rect(xs[l], t * Sizes.row, xs[r + 1] - xs[l], (b - t + 1) * Sizes.row);
    }
    readonly property int firstRow: Math.max(0, Math.floor(view.contentY / Sizes.row))
    readonly property int firstCol: Math.max(0, Moves.columnAt(xs, view.contentX) - 2)   // words that begin out of sight still run in
    readonly property int highNow: Math.ceil(view.height / Sizes.row) + 1
    readonly property int wideNow: Moves.columnAt(xs, view.contentX + view.width) - firstCol + 2
    property int high: 1
    property int across: 1
    onHighNowChanged: if (highNow > high) high = highNow
    onWideNowChanged: if (wideNow > across) across = wideNow
    readonly property bool named: store.info.heading === true && view.contentY >= Sizes.row * 0.5

    // --- Going somewhere ---
    function show(r, c) {
        const x = xs[Math.min(c, columns - 1)], w = xs[Math.min(c, columns - 1) + 1] - x, y = r * Sizes.row;
        view.cancelFlick();
        if (x < view.contentX || w > view.width) view.contentX = x; else if (x + w > view.contentX + view.width) view.contentX = x + w - view.width;
        if (y < view.contentY) view.contentY = y; else if (y + Sizes.row > view.contentY + view.height) view.contentY = y + Sizes.row - view.height;
    }
    function go(r, c, extend) {
        r = Math.max(0, Math.min(Moves.ROWS - 1, r)); c = Math.max(0, Math.min(Moves.COLS - 1, c));
        drop();
        if (!extend) { row = r; col = c; more = []; }
        endRow = r; endCol = c;
        show(r, c);
        moved();
    }
    function drop() { if (inside !== null) { inside = null; endRow = row; endCol = col; } }
    function choose(a, keep) {
        more = keep ? areas : [];
        inside = null;
        row = a[0]; col = a[1]; endRow = a[2]; endCol = a[3];
        moved();
    }
    // The arrows move the far end of a choice when it grows. A choice of whole columns stays whole.
    function step(dr, dc, extend, far) {
        tabbedFrom = -1;
        const r = extend ? endRow : row, c = extend ? endCol : col;
        const to = far ? Moves.jump(store.filled, r, c, dr, dc, [(store.info.rows ?? 1) - 1, (store.info.cols ?? 1) - 1]) : [r + dr, c + dc];
        go(to[0], to[1], extend);
    }
    function open() { sheet.end(); view.contentX = 0; view.contentY = 0; tabbedFrom = -1; found = []; go(0, 0, false); }

    // --- Typing in a cell ---
    function typed() { return store.typed(row, col); }
    property string original: ""
    property bool conflict: false
    function remember() { original = typed(); }
    // Labels need not be unique. Never infer identity from the neighbouring text.
    function stay(came) {
        if (!editing || conflict) return;
        const target = Moves.destination(row, col, came);
        if (target === null) { conflict = true; return; }
        if (came.moves) {
            tabbedFrom = -1; pointing = null;
            go(target[0], target[1], false); sketch();
        }
        if (original !== typed()) conflict = true;
    }
    Connections { target: sheet.store; function onCameChanged() { if (sheet.store.came !== null) sheet.stay(sheet.store.came); } }
    function begin(text) {
        line.text = text; line.cursorPosition = text.length;
        swift = false; editing = true;
        remember(); show(row, col); sketch();
    }
    // Rejections can arrive after the next cell is already being typed. Finish
    // that cell first, then require a decision for each interrupted draft.
    property var rejected: []
    function end() {
        editing = false; conflict = false; swift = false; pointing = null; draft = null; line.text = "";
        if (rejected.length) {
            const next = rejected.shift();
            go(next.r, next.c, false);
            begin(next.text);
            conflict = true;
        }
    }
    function applyHere() { if (conflict) { conflict = false; commit(0, 0); } }
    // What could not be taken is not lost: it stands in its cell again, to be put right, on its row if the rows moved.
    function giveBack(r, c, text, was, reply) {
        if (editing) {
            const to = reply.came ? Moves.destination(r, c, reply.came) : null;
            rejected.push({ r: to ? to[0] : r, c: to ? to[1] : c, text: text });
            return;
        }
        go(r, c, false);
        begin(text);
        original = was;
        if (reply.came) stay(reply.came);
        else if (reply.missed || typed() !== was) conflict = true;
    }
    function commit(dr, dc) {
        if (conflict) return;
        if (editing) {
            const now = line.text;
            const was = typed(), r = row, c = col;
            end();
            if (now !== was) store.put(r, c, now, v => { if (!v.ok || v.missed) giveBack(r, c, now, was, v); });
        }
        if (!editing && (dr !== 0 || dc !== 0)) after(dr, dc);
    }
    // Return after a run of Tab goes back under where the run began; in a choice of cells both stay inside it.
    function after(dr, dc) {
        if (!single && more.length === 0) {
            const a = area, w = a[3] - a[1] + 1, h = a[2] - a[0] + 1;
            let n = dc !== 0 ? (row - a[0]) * w + (col - a[1]) + dc : (col - a[1]) * h + (row - a[0]) + dr;
            n = (n + w * h) % (w * h);
            const r = dc !== 0 ? a[0] + Math.floor(n / w) : a[0] + n % h, c = dc !== 0 ? a[1] + n % w : a[1] + Math.floor(n / h);
            inside = a; row = r; col = c; show(r, c); moved();
            return;
        }
        if (dc !== 0) { const from = tabbedFrom < 0 ? col : tabbedFrom; go(row, col + dc, false); tabbedFrom = from; }
        else { const c = tabbedFrom < 0 ? col : tabbedFrom; go(row + dr, c, false); tabbedFrom = -1; }
    }

    function sketch() {
        if (!editing || line.text[0] !== "=") { draft = null; return; }
        const now = line.text, at = line.cursorPosition;
        store.ask({ do: "draft", src: now, caret: at, at: [row, col] }, v => { if (v.ok && editing && line.text === now && line.cursorPosition === at) { draft = v.draft; offers.offers = pointing === null ? v.draft.offers : []; } });
    }
    function put(from, to, words) {
        const t = line.text;
        line.text = t.slice(0, from) + words + t.slice(to);
        line.cursorPosition = from + words.length;
        sketch();
    }
    function take(offer) { const at = line.cursorPosition; put(at - (draft ? draft.word ?? 0 : 0), at, offer.put); }
    // A cell pressed while a formula is typed goes into it: by its column's heading when it is in this very row.
    function point(r, c, r2, c2, fresh, column) {
        const at = fresh ? { from: line.cursorPosition, to: line.cursorPosition } : pointing;
        const heads = store.info.heading ? store.info.heads ?? {} : {};
        const a = Moves.areaOf(r, c, r2, c2), one = a[0] === a[2] && a[1] === a[3];
        const words = column ? (a[1] === a[3] && heads[c] ? heads[c] : Moves.letters(a[1]) + ":" + Moves.letters(a[3]))
                    : one && r === row && c !== col && row > 0 && heads[c] ? heads[c] : Moves.areaName(a);
        pointing = { from: at.from, to: at.from + words.length, r: r, c: c, r2: r2, c2: c2 };
        const keep = pointing;
        put(at.from, at.to, words);
        pointing = keep;
        show(r2, c2);
    }
    readonly property bool canPoint: editing && (pointing !== null || Moves.canPoint(line.text, line.cursorPosition))

    function keys(event) {
        const k = event.key, shift = !!(event.modifiers & Qt.ShiftModifier), ctrl = !!(event.modifiers & Qt.ControlModifier);
        const dr = k === Qt.Key_Down ? 1 : k === Qt.Key_Up ? -1 : 0, dc = k === Qt.Key_Right ? 1 : k === Qt.Key_Left ? -1 : 0;
        if (editing) {
            if (ctrl && k === Qt.Key_S) { event.accepted = false; return; }
            if (offers.open && !ctrl) {
                if (dr !== 0) { offers.walk(dr); event.accepted = true; return; }
                if (k === Qt.Key_Tab) { take(offers.offers[offers.at]); event.accepted = true; return; }
            }
            if (k === Qt.Key_Return || k === Qt.Key_Enter) { if (!event.isAutoRepeat) commit(shift ? -1 : 1, 0); event.accepted = true; }
            else if (k === Qt.Key_Tab || k === Qt.Key_Backtab) { commit(0, k === Qt.Key_Tab ? 1 : -1); event.accepted = true; }
            else if (k === Qt.Key_Escape) { if (offers.open) offers.offers = []; else { end(); store.hush(); } event.accepted = true; }
            else if (k === Qt.Key_F4) { const p = Moves.pin(line.text, line.cursorPosition); if (p) { line.text = p.text; line.cursorPosition = p.caret; sketch(); } event.accepted = true; }
            else if ((dr !== 0 || dc !== 0) && canPoint && (swift || pointing !== null)) {
                const p = pointing ?? { r: row, c: col, r2: row, c2: col };
                const r = Math.max(0, p.r2 + dr), c = Math.max(0, p.c2 + dc);
                if (shift) point(p.r, p.c, r, c, pointing === null, false); else point(r, c, r, c, pointing === null, false);
                event.accepted = true;
            } else if ((dr !== 0 || dc !== 0) && swift && line.text[0] !== "=" && !shift && !ctrl) { commit(dr, dc); event.accepted = true; }
            else if (dr !== 0) event.accepted = true;
            else pointing = null;
            return;
        }
        if (dr !== 0 || dc !== 0) { drop(); step(dr, dc, shift, ctrl); }
        else if (k === Qt.Key_Return || k === Qt.Key_Enter) after(shift ? -1 : 1, 0);
        else if (k === Qt.Key_Tab || k === Qt.Key_Backtab) after(0, k === Qt.Key_Tab ? 1 : -1);
        else if (k === Qt.Key_F2) { if (!event.isAutoRepeat) begin(typed()); }
        else if (k === Qt.Key_Home) go(ctrl ? 0 : shift ? endRow : row, 0, shift);
        else if (k === Qt.Key_End) go(ctrl ? Math.max(0, (store.info.rows ?? 1) - 1) : shift ? endRow : row, Math.max(0, (store.info.cols ?? 1) - 1), shift);
        else if (k === Qt.Key_PageDown || k === Qt.Key_PageUp) { const by = (Math.floor(view.height / Sizes.row) - 1) * (k === Qt.Key_PageDown ? 1 : -1); go((shift ? endRow : row) + by, shift ? endCol : col, shift); }
        else if (k === Qt.Key_Menu || k === Qt.Key_F10 && shift) { const b = boxOf([row, col, row, col]); asked(b.x - view.contentX + view.x + Style.stepGroup, b.y - view.contentY + view.y + b.height, true); }
        else { keyed(event); return; }
        event.accepted = true;
    }

    // --- The sheet under the pointer ---
    function rowAt(y) { return Math.max(0, Math.min(rows - 1, Math.floor((y + view.contentY) / Sizes.row))); }
    function colAt(x) { return Moves.columnAt(xs, Math.max(0, x + view.contentX)); }
    property string pull: ""                    // what a drag is doing: cells, columns, rows, carry, point
    property var carry: null
    function pressAt(x, y, mods, what) {
        if (conflict) return;
        const r = rowAt(y), c = colAt(x);
        if (canPoint && what !== "rows") { pull = what === "columns" ? "pointcolumns" : "point"; point(r, c, r, c, pointing === null, what === "columns"); return; }
        if (editing) commit(0, 0);
        if (editing) return;
        drop(); tabbedFrom = -1; pull = what;
        const shift = !!(mods & Qt.ShiftModifier), ctrl = !!(mods & Qt.ControlModifier);
        if (what === "columns") { if (shift) { row = 0; endRow = Moves.ROWS - 1; endCol = c; } else { more = ctrl ? areas : []; row = 0; col = c; endRow = Moves.ROWS - 1; endCol = c; } }
        else if (what === "rows") { if (shift) { col = 0; endCol = Moves.COLS - 1; endRow = r; } else { more = ctrl ? areas : []; row = r; col = 0; endRow = r; endCol = Moves.COLS - 1; } }
        else if (shift) { endRow = r; endCol = c; }
        else { more = ctrl ? areas : []; row = r; col = c; endRow = r; endCol = c; }
        moved();
    }
    function pullTo(x, y) {
        reach(x, y);
        edge.across = x < 0 ? -1 : x > view.width ? 1 : 0; edge.down = y < 0 ? -1 : y > view.height ? 1 : 0;
        edge.px = x; edge.py = y;
        edge.running = pull !== "" && (edge.across !== 0 || edge.down !== 0);
    }
    function reach(x, y) {
        const r = rowAt(y), c = colAt(x);
        if (pull === "point") { if (r !== pointing.r2 || c !== pointing.c2) point(pointing.r, pointing.c, r, c, false, false); }
        else if (pull === "pointcolumns") { if (c !== pointing.c2) point(pointing.r, pointing.c, pointing.r, c, false, true); }
        else if (pull === "columns") { if (c !== endCol) { endCol = c; moved(); } }
        else if (pull === "rows") { if (r !== endRow) { endRow = r; moved(); } }
        else if (pull === "carry") carry = Moves.carried(area, r, c);
        else if (pull === "cells" && (r !== endRow || c !== endCol)) { endRow = r; endCol = c; moved(); }
    }
    function letGo() {
        edge.stop();
        if (pull === "carry" && carry !== null && Moves.areaName(carry) !== Moves.areaName(area)) {
            const to = carry;
            store.change({ do: "fill", from: area, to: to });
            choose(to, false);
        }
        carry = null; pull = "";
    }
    // A drag held past an edge takes the sheet along.
    Timer {
        id: edge
        property int across: 0
        property int down: 0
        property real px: 0
        property real py: 0
        interval: Style.quick > 0 ? 50 : 100
        repeat: true
        onTriggered: {
            view.contentX = Math.max(0, Math.min(view.contentWidth - view.width, view.contentX + across * Sizes.row));
            view.contentY = Math.max(0, Math.min(view.contentHeight - view.height, view.contentY + down * Sizes.row));
            sheet.reach(Math.max(0, Math.min(view.width - 1, px)), Math.max(0, Math.min(view.height - 1, py)));
        }
    }
    component Hand: PressArea {
        id: hand
        property string what: "cells"
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        function at(mouse) { const p = mapToItem(view, mouse.x, mouse.y); return p; }
        onPressed: mouse => {
            preventStealing = !finger;
            sheet.forceActiveFocus();
            if (finger || mouse.button === Qt.RightButton) return;
            const p = at(mouse);
            sheet.pressAt(p.x, p.y, mouse.modifiers, what);
        }
        onPositionChanged: mouse => { if (pressed && !finger && sheet.pull !== "") { const p = at(mouse); sheet.pullTo(p.x, p.y); } }
        onReleased: sheet.letGo()
        onCanceled: sheet.letGo()
        onClicked: mouse => { if (finger && mouse.button === Qt.LeftButton) { const p = at(mouse); sheet.pressAt(p.x, p.y, 0, what); sheet.letGo(); } }
        onAsked: (x, y) => {
            if (sheet.conflict) return;
            const p = mapToItem(view, x, y), r = sheet.rowAt(p.y), c = sheet.colAt(p.x);
            if (sheet.editing) sheet.commit(0, 0);
            if (sheet.editing) return;
            if (!sheet.areas.some(a => Moves.holds(a, what === "columns" ? a[0] : r, what === "rows" ? a[1] : c))) { sheet.pressAt(p.x, p.y, 0, what); sheet.letGo(); }
            sheet.asked(p.x + view.x, p.y + view.y, false);
        }
    }

    // --- The cells ---
    Flickable {   // ends: the ruled lines run on to the window's edge
        id: view
        anchors { fill: parent; leftMargin: Sizes.numbers; topMargin: Sizes.heads }
        clip: true
        contentWidth: sheet.xs[sheet.columns]
        contentHeight: sheet.rows * Sizes.row
        boundsBehavior: Flickable.StopAtBounds
        acceptedButtons: Qt.NoButton            // a mouse chooses cells; the wheel, two fingers and a finger on the screen travel

        Repeater {
            model: sheet.high
            Item {
                id: strip
                required property int index
                // The same few rows and cells go round as the sheet travels.
                readonly property int r: sheet.firstRow + ((index - sheet.firstRow) % sheet.high + sheet.high) % sheet.high
                y: r * Sizes.row
                width: view.contentWidth; height: Sizes.row
                visible: r < sheet.rows
                Rectangle {
                    anchors.bottom: parent.bottom
                    width: parent.width; height: Style.hairline
                    color: Theme.tint(strip.r === 0 && sheet.store.info.heading === true ? Sizes.ruleHeads : Sizes.ruleRow)
                }
                Repeater {
                    model: sheet.across
                    SheetCell {
                        required property int index
                        home: sheet
                        r: strip.r
                        c: sheet.firstCol + ((index - sheet.firstCol) % sheet.across + sheet.across) % sheet.across
                        visible: c < sheet.columns
                        x: visible ? sheet.xs[c] : 0
                        width: visible ? sheet.xs[c + 1] - x : 0
                        height: Sizes.row
                    }
                }
            }
        }
        Repeater {
            model: sheet.across
            Rectangle {
                required property int index
                readonly property int c: sheet.firstCol + index
                visible: c < sheet.columns
                x: visible ? sheet.xs[c + 1] - Style.hairline : 0
                y: view.contentY
                width: Style.hairline; height: view.height
                color: Theme.tint(Sizes.ruleColumn)
            }
        }
        // What another hand changed, for a little while.
        Repeater {
            model: sheet.store.came ? sheet.store.came.cells.slice(0, 400) : []
            Mark { required property var modelData; a: [modelData[0], modelData[1], modelData[0], modelData[1]]; color: Theme.withAlpha(Theme.magenta, Sizes.wash) }
        }
        Repeater {
            model: sheet.found.filter(f => f[0] >= sheet.firstRow && f[0] < sheet.firstRow + sheet.high)
            Mark { required property var modelData; a: [modelData[0], modelData[1], modelData[0], modelData[1]]; color: Theme.withAlpha(Theme.yellow, Sizes.wash) }
        }
        // What the formula reads.
        Repeater {
            model: sheet.editing ? (sheet.draft ? sheet.draft.areas : []) : sheet.reads.map(a => ({ a: a, from: -1, to: -1 }))
            Mark {
                required property var modelData
                readonly property bool here: sheet.editing && line.cursorPosition >= modelData.from && line.cursorPosition <= modelData.to
                a: modelData.a
                color: Theme.accentTint(here ? Style.fillSelected : Style.fillHover)
                border.width: here ? Style.focusWidth : Style.hairline
                border.color: Theme.accentTint(here ? 1 : Sizes.pressed)
            }
        }
        // The choice, and where you are.
        Repeater {
            model: sheet.editing || sheet.single ? [] : sheet.areas
            Mark { required property var modelData; a: modelData; color: Theme.accentTint(Style.fillSelected); border.width: Style.hairline; border.color: Theme.accentTint(Style.rimLit) }
        }
        // What was copied, until it is pasted or something else is done.
        Mark { visible: sheet.store.copied !== null; a: sheet.store.copied ? sheet.store.copied.area : [0, 0, 0, 0]; border.width: Style.hairline; border.color: Theme.tint(Style.textDim) }
        Mark { visible: sheet.carry !== null; a: sheet.carry ?? sheet.area; border.width: Style.hairline; border.color: Theme.accent }
        Mark { visible: !sheet.editing; a: [sheet.row, sheet.col, sheet.row, sheet.col]; border.width: Style.focusWidth; border.color: sheet.activeFocus ? Theme.accent : Theme.accentTint(Sizes.pressed) }

        Hand { id: hands; anchors.fill: parent; cursorShape: Qt.ArrowCursor
            onDoubleClicked: mouse => { if (mouse.button === Qt.LeftButton && !sheet.editing) sheet.begin(sheet.typed()); } }

        // The corner that carries the choice on: numbers count on, days go on, formulas move along.
        Rectangle {
            readonly property var box: sheet.boxOf(sheet.area)
            visible: !sheet.editing && sheet.more.length === 0 && !Moves.whole(sheet.area).rows && !Moves.whole(sheet.area).columns
            x: box.x + box.width - width / 2 - Style.hairline; y: box.y + box.height - height / 2 - Style.hairline
            width: Sizes.handle; height: width; radius: Style.stepHair
            color: Theme.accent
            border.width: Style.hairline; border.color: Theme.background
            MouseArea {
                anchors.centerIn: parent
                width: Style.stepRegion; height: width
                cursorShape: Qt.CrossCursor
                preventStealing: true
                onPressed: { sheet.forceActiveFocus(); sheet.pull = "carry"; }
                onPositionChanged: mouse => { const p = mapToItem(view, mouse.x, mouse.y); sheet.pullTo(p.x, p.y); }
                onReleased: sheet.letGo()
                onCanceled: { sheet.carry = null; sheet.letGo(); }
            }
        }

        // The line itself, over its cell, as wide as what is in it.
        Rectangle {
            id: well
            readonly property var box: sheet.boxOf([sheet.row, sheet.col, sheet.row, sheet.col])
            readonly property bool out: sheet.editing || line.inputMethodComposing
            opacity: out ? 1 : 0
            x: box.x; y: box.y
            width: Math.max(box.width, Math.min(line.implicitWidth + Sizes.cellPad * 2 + Style.stepSnug, view.contentX + view.width - box.x))
            height: box.height
            color: Theme.surface
            border.width: Style.focusWidth; border.color: Theme.accent
            radius: Sizes.cellCorner
            TextInput {
                id: line
                focus: true
                anchors { fill: parent; leftMargin: Sizes.cellPad; rightMargin: Sizes.cellPad }
                verticalAlignment: TextInput.AlignVCenter
                enabled: true
                clip: true
                color: Theme.foreground
                selectionColor: Theme.accentTint(Style.fillSelection)
                selectedTextColor: Theme.foreground
                selectByMouse: true
                activeFocusOnTab: false
                maximumLength: 10000
                font.family: Style.uiFamily
                font.pixelSize: Sizes.text
                font.weight: Font.Medium
                font.features: { "tnum": 1 }
                cursorDelegate: Caret {}
                cursorVisible: well.out && activeFocus
                Accessible.role: Accessible.EditableText
                Accessible.name: Moves.areaName(sheet.area) + (sheet.store.filled(sheet.row, sheet.col) ? ", " + sheet.store.at(sheet.row, sheet.col).t : "")
                Keys.onPressed: event => sheet.keys(event)
                Keys.onShortcutOverride: event => event.accepted = !sheet.editing && !!(event.modifiers & Qt.ControlModifier)
                onTextEdited: {
                    if (!sheet.editing) { sheet.editing = true; sheet.swift = true; sheet.remember(); sheet.show(sheet.row, sheet.col); }
                    sheet.pointing = null;
                    sheet.sketch();
                }
                onCursorPositionChanged: if (sheet.editing && sheet.pointing === null && text[0] === "=") Qt.callLater(sheet.sketch)
            }
        }
    }
    component Mark: Rectangle {
        property var a: [0, 0, 0, 0]
        readonly property var box: sheet.boxOf(a)
        visible: true
        x: box.x; y: box.y
        width: box.width - Style.hairline; height: box.height - Style.hairline
        color: "transparent"
        radius: Sizes.cellCorner
    }

    // --- The columns by name, the rows by number ---
    Item {
        id: names
        anchors { left: view.left; right: view.right; top: parent.top }
        height: Sizes.heads
        clip: true
        Repeater {
            model: sheet.across
            Item {
                id: name
                required property int index
                readonly property int c: sheet.firstCol + index
                readonly property bool on: sheet.areas.some(a => c >= a[1] && c <= a[3])
                readonly property string head: sheet.named && sheet.store.info.heads ? (sheet.store.info.heads[c] ?? "").replace(/^\[|\]$/g, "") : ""
                visible: c < sheet.columns
                x: visible ? sheet.xs[c] - view.contentX : 0
                width: visible ? sheet.xs[c + 1] - sheet.xs[c] : 0
                height: parent.height
                Rectangle { anchors.fill: parent; visible: name.on; color: Theme.accentTint(Style.fillSelected) }
                Label {
                    id: letter
                    anchors.verticalCenter: parent.verticalCenter
                    x: name.head !== "" ? parent.width - width - Sizes.cellPad : Math.round((parent.width - width) / 2)
                    micro: true
                    text: Moves.letters(name.c)
                    visible: name.head === "" || sheet.wide(name.head) * 1.05 + width + Sizes.cellPad * 2 + Style.stepTight <= name.width   // the name goes before the letter
                    dim: name.on ? 1 : Style.textDim
                }
                Label {
                    anchors { left: parent.left; leftMargin: Sizes.cellPad; right: letter.visible ? letter.left : parent.right; rightMargin: Style.stepTight; verticalCenter: parent.verticalCenter }
                    visible: name.head !== ""
                    text: name.head
                    font.pixelSize: Sizes.text; font.weight: Font.DemiBold
                }
                Rectangle { anchors { right: parent.right; top: parent.top; bottom: parent.bottom; topMargin: Style.stepSnug; bottomMargin: Style.stepSnug } width: Style.hairline; color: Theme.tint(Style.lineHair) }
            }
        }
        Hand { anchors.fill: parent; what: "columns"; Accessible.ignored: true }
        // A column's edge: dragged it is as wide as you say, pressed twice as wide as what is in it.
        Repeater {
            model: sheet.across
            MouseArea {
                required property int index
                readonly property int c: sheet.firstCol + index
                property real from: 0
                property real had: 0
                visible: c < sheet.columns
                x: visible ? sheet.xs[c + 1] - view.contentX - Sizes.grip : 0
                width: Sizes.grip * 2; height: parent.height
                cursorShape: Qt.SplitHCursor
                preventStealing: true
                onPressed: mouse => { from = mapToItem(names, mouse.x, 0).x; had = sheet.xs[c + 1] - sheet.xs[c]; }
                onPositionChanged: mouse => { if (pressed) sheet.pulled = { c: c, w: Math.max(Sizes.least, Math.min(Sizes.most, Math.round((had + mapToItem(names, mouse.x, 0).x - from) / Style.fontScale))) }; }
                onReleased: { if (sheet.pulled !== null) { const p = sheet.pulled; sheet.widen({ [p.c]: p.w }); } }
                onCanceled: sheet.pulled = null
                onDoubleClicked: sheet.fit(c)
            }
        }
        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: Style.hairline; color: Theme.tint(Style.lineHair) }
    }
    function widen(widths) { store.change({ do: "width", widths: widths }, () => sheet.pulled = null); }
    // As wide as the widest thing in it; with a whole choice of columns, every one of them.
    function fit(c) {
        const some = Moves.whole(area).columns && c >= area[1] && c <= area[3], widths = {};
        for (let x = some ? area[1] : c; x <= (some ? Math.min(area[3], columns - 1) : c); x++) {
            let w = 0;
            for (let r = 0; r < (store.info.rows ?? 0); r++) { const v = store.at(r, x); if (v !== undefined && v.k !== "s") w = Math.max(w, wide(v.t) * (r === 0 && store.info.heading ? 1.06 : 1)); }
            if (w > 0) widths[x] = Math.max(Sizes.least * 2, Math.min(Sizes.most / 2, Math.ceil((w + Sizes.cellPad * 2 + Style.stepHair) / Style.fontScale)));
        }
        if (Object.keys(widths).length) widen(widths);
    }
    Item {
        anchors { left: parent.left; top: view.top; bottom: view.bottom }
        width: Sizes.numbers
        clip: true
        Repeater {
            model: sheet.high
            Item {
                id: number
                required property int index
                readonly property int r: sheet.firstRow + index
                readonly property bool on: sheet.areas.some(a => r >= a[0] && r <= a[2])
                visible: r < sheet.rows
                y: r * Sizes.row - view.contentY
                width: parent.width; height: Sizes.row
                Rectangle { anchors.fill: parent; visible: number.on; color: Theme.accentTint(Style.fillSelected) }
                Label { anchors.centerIn: parent; micro: true; text: String(number.r + 1); dim: number.on ? 1 : Style.textDim }
            }
        }
        Hand { anchors.fill: parent; what: "rows"; Accessible.ignored: true }
        Rectangle { anchors.right: parent.right; width: Style.hairline; height: parent.height; color: Theme.tint(Style.lineHair) }
    }
    // The corner: all of it.
    Pressable {   // keys: Ctrl+A
        width: Sizes.numbers; height: Sizes.heads
        radius: 0
        accessibleName: Words.tr("Choose every cell")
        onClicked: { sheet.forceActiveFocus(); sheet.all(); }
        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: Style.hairline; color: Theme.tint(Style.lineHair) }
        Rectangle { anchors.right: parent.right; width: Style.hairline; height: parent.height; color: Theme.tint(Style.lineHair) }
    }
    function all() {
        if (editing) commit(0, 0);
        if (editing) return;
        drop(); choose([0, 0, Math.max(0, (store.info.rows ?? 1) - 1), Math.max(0, (store.info.cols ?? 1) - 1)], false);
    }

    Offers {
        id: offers
        readonly property var box: sheet.boxOf([sheet.row, sheet.col, sheet.row, sheet.col])
        readonly property real under: box.y - view.contentY + view.y + box.height + Style.stepTight
        x: Math.max(Style.stepTight, Math.min(sheet.width - width - Style.stepTight, box.x - view.contentX + view.x))
        y: under + height > sheet.height && box.y - view.contentY + view.y > height ? box.y - view.contentY + view.y - height - Style.stepTight : under
        z: 5
        shown: sheet.shown
        onChosen: offer => { sheet.take(offer); line.forceActiveFocus(); }
    }
}
