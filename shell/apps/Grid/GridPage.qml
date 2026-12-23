// Grid's page: the tables at the left and the open one at the right, or one of the two in a narrow window. Over the
// sheet one line: where you are and what the cell holds, or, while a formula is typed, what is typed; Find and a
// table's name are written in the same place. Under it what the choice comes to, or why a cell has no answer.
// See docs/grid.md.
import QtQuick
import Quickshell
import Quickshell.Io
import "../Look"
import "../Parts"
import "../Shared"
import "Moves.js" as Moves

FocusScope {
    id: page
    property GridModel store
    enabled: !store || (!store.switching && !store.leaving && !store.afterEdit)
    readonly property bool wide: width >= Sizes.wideAbove
    readonly property bool broken: store !== null && store.problem !== ""
    readonly property bool some: store !== null && store.openId !== ""
    readonly property bool bare: store !== null && store.loaded && store.tables.length === 0 && !some
    property bool atTable: true                       // narrow: the table is on show, not the list
    readonly property bool listShown: !broken && !bare && (wide || !atTable || !some)
    readonly property bool tableShown: !broken && some && (wide || atTable)
    property string asking: ""                        // find, name: what the line over the sheet asks for
    property string cursorId: ""
    property bool first: true

    // --- The list ---
    property var matches: []
    property int queryNumber: 0
    property bool searching: false
    property bool acceptWhenReady: false
    readonly property var kept: !store ? [] : search.text.trim() === "" ? store.tables
        : store.tables.filter(t => matches.includes(t.id))
    function filterTables() {
        queryNumber++;
        searching = search.text.trim() !== "";
        if (searching) filterPause.restart();
        else { filterPause.stop(); cursorId = store ? store.openId : ""; }
    }
    Timer {
        id: filterPause
        interval: Sizes.findPause
        onTriggered: {
            const n = page.queryNumber;
            page.store.ask({ do: "search", word: search.text.trim() }, v => {
                if (n !== page.queryNumber) return;
                page.matches = v.matches ?? [];
                page.searching = false;
                page.cursorId = page.kept.length ? page.kept[0].id : "";
                const accept = page.acceptWhenReady && search.active;
                page.acceptWhenReady = false;
                if (accept) page.accept();
            });
        }
    }
    readonly property var listed: {
        const rows = [], now = new Date(), from = (days) => new Date(now.getFullYear(), now.getMonth(), now.getDate() - days);
        let last = "";
        for (const t of kept) {
            const d = new Date(t.modified * 1000);
            const today = d >= from(0), heading = today ? Words.tr("Today") : d >= from(1) ? Words.tr("Yesterday") : Words.tr("Earlier");
            if (heading !== last) { rows.push({ heading: heading, table: null }); last = heading; }
            rows.push({ heading: "", table: t, when: today ? Style.formatTime(d) : Words.date(d, d.getFullYear() === now.getFullYear() ? "d MMM" : "d MMM yyyy") });
        }
        return rows;
    }
    function finishEdit() {
        if (sheet.editing) sheet.commit(0, 0);
        return !sheet.editing;
    }
    function open(id) { if (!finishEdit()) return; cursorId = id; atTable = true; if (id !== store.openId) store.open(id); else sheet.forceActiveFocus(); }
    function move(by) {
        if (kept.length === 0) return;
        const at = kept.findIndex(t => t.id === cursorId);
        cursorId = kept[at < 0 ? 0 : Math.max(0, Math.min(kept.length - 1, at + by))].id;
        rowFollow.row(listed.findIndex(r => r.table !== null && r.table.id === cursorId));
    }
    function accept() { if (searching) { acceptWhenReady = true; return; } const t = kept.find(k => k.id === cursorId) ?? kept[0]; if (t) open(t.id); }
    function look() {
        if (!finishEdit()) return;
        asking = "";
        sheet.found = [];
        atTable = false;
        store.list();
        search.take();
        search.selectAll();
    }
    function fresh() { if (finishEdit()) store.fresh(); }
    // A first table that shows what a table does: each row works itself out, and the total under them.
    function budget() {
        const item = Words.tr("What"), price = Words.tr("Price"), count = Words.tr("Count"), cost = Words.tr("Cost");
        const said = h => /^[^\W\d]\w*$/.test(h) ? h : "[" + h + "]", row = "=" + said(price) + "*" + said(count);
        store.fresh({ name: Words.tr("Budget"),
            rows: [[item, price, count, cost], [Words.tr("Rent"), "900", "1", row], [Words.tr("Food"), Words.figure("85.5"), "4", row], [Words.tr("Travel"), "12", "10", row], [Words.tr("Total"), "", "", "=SUM(" + said(cost) + ")"]],
            widths: { 0: 160 }, looks: [[[1, 1, 3, 1], { form: "money", sign: sign }], [[4, 0, 4, 3], { bold: true }]] });
    }
    readonly property string sign: Qt.locale().currencySymbol(Locale.CurrencySymbol) || "$"

    // Asked for from outside (takumi grid open <table>), or at the start: the one last worked in.
    function reveal(id) { if (id !== "") { first = false; open(id); } }
    function settle() {
        if (sheet.editing) sheet.forceActiveFocus();
        else if (tableShown && asking === "find") word.take();
        else if (tableShown && asking === "name") title.take();
        else if (listShown && (!tableShown || search.active)) search.take();
        else if (tableShown) sheet.forceActiveFocus();
    }
    onListShownChanged: Qt.callLater(page.settle)
    onTableShownChanged: Qt.callLater(page.settle)
    function close() { if (finishEdit()) store.quit(false); }
    function save() { if (finishEdit()) store.save(); }

    Connections {
        target: page.store
        function onOpenIdChanged() {
            if (page.store.openId !== "" || page.after === "") return;
            const id = page.after;
            page.after = "";
            Qt.callLater(() => page.store.open(id, true));
        }
        function onOpened(made) { page.cursorId = page.store.openId; page.asking = ""; page.atTable = true; sheet.open(); if (page.naming) page.named(); else Qt.callLater(() => sheet.forceActiveFocus()); }
        function onTablesChanged() { if (search.text.trim() !== "") page.filterTables(); if (page.first && page.store.tables.length > 0) { page.first = false; if (page.store.openId === "" && page.wide) page.store.open(page.store.tables[0].id); } }
        function onChanged(area) { sheet.choose([Math.min(area[0], Moves.ROWS - 1), area[1], area[2], area[3]], false); sheet.show(area[0], area[1]); }
        function onTurnChanged() { page.sum(); }
    }
    // What the choice comes to, asked once things rest.
    property var sums: null
    function sum() { if (some) totals.restart(); else sums = null; }
    Timer {
        id: totals
        interval: 40
        onTriggered: {
            const name = JSON.stringify(sheet.areas) + sheet.row + "," + sheet.col;
            page.store.ask({ do: "sums", areas: sheet.areas, at: [sheet.row, sheet.col] }, v => {
                if (!v.ok || name !== JSON.stringify(sheet.areas) + sheet.row + "," + sheet.col) return;
                page.sums = v.sums; sheet.reads = v.reads;
            });
        }
    }

    // --- Doing ---
    readonly property var here: { const t = store ? store.turn : 0; return store ? store.at(sheet.row, sheet.col) : undefined; }
    function dress(look) { store.change({ do: "dress", areas: sheet.areas, look: look }); }
    function clear() { store.change({ do: "clear", areas: sheet.areas }); }
    function copy(cut) { store.copy(sheet.area, cut, () => { store.tell(cut ? Words.tr("Cut: paste moves it") : Words.tr("Copied")); }); }
    function paste() { const words = Quickshell.clipboardText; if (words !== "") store.change({ do: "paste", areas: sheet.areas, text: words }, v => { if (v.area) sheet.choose(v.area, false); }); }
    function sort(falling) { store.change({ do: "sort", column: sheet.col, falling: falling }); }
    function insert(down, after) {
        const a = sheet.area, n = Math.min(500, down ? a[2] - a[0] + 1 : a[3] - a[1] + 1);
        store.change({ do: "insert", down: down, at: down ? (after ? a[2] + 1 : a[0]) : (after ? a[3] + 1 : a[1]), count: n });
    }
    function removeLines(down) {
        const a = sheet.area;
        store.change({ do: "delete", down: down, at: down ? a[0] : a[1], count: down ? a[2] - a[0] + 1 : a[3] - a[1] + 1 }, () => sheet.go(down ? a[0] : sheet.row, down ? sheet.col : a[1], false));
    }
    function heading(on) { store.change({ do: "heading", on: on }); }
    function carry(down) {
        const a = sheet.area;
        const from = down ? [a[0], a[1], a[0], a[3]] : [a[0], a[1], a[2], a[1]];
        if (a[2] === a[0] && down) { if (a[0] > 0) store.change({ do: "fill", from: [a[0] - 1, a[1], a[0] - 1, a[3]], to: [a[0] - 1, a[1], a[0], a[3]] }); }
        else if (a[3] === a[1] && !down) { if (a[1] > 0) store.change({ do: "fill", from: [a[0], a[1] - 1, a[2], a[1] - 1], to: [a[0], a[1] - 1, a[2], a[1]] }); }
        else store.change({ do: "fill", from: from, to: a });
    }
    // Under the choice, or for one cell of the numbers over it. From the figures under the sheet, the menu and Alt+=.
    function total(name) { if (!finishEdit()) return; store.change({ do: "total", area: sheet.area, name: name }, v => { if (v.area) { sheet.choose(v.area, false); sheet.show(v.area[0], v.area[1]); } }); }
    function remove(id) {
        if (!finishEdit()) return;
        const at = store.tables.findIndex(t => t.id === id), next = store.tables[at + 1] ?? store.tables[at - 1], open = id === store.openId;
        store.remove(id);
        if (open && next && wide) { after = next.id; }
    }
    property string after: ""                         // the table to show once the one in the Trash has gone
    function listMenu(id, x, y) {
        menu.show(x, y, [
            { words: Words.tr("Make a copy"), act: () => { if (page.finishEdit()) store.duplicate(id); } },
            { words: Words.tr("Give it another name"), act: () => { open(id); naming = true; if (store.openId === id) named(); } },
            { words: Words.tr("Show its file"), act: () => showFile(id) }, null,
            { words: Words.tr("Move it to the Trash"), act: () => remove(id) }], false);
    }
    property bool naming: false                       // the table being opened is to be given a name
    function named() { naming = false; Qt.callLater(() => page.ask("name")); }
    function showFile(id) { Quickshell.execDetached(["takumi", "files", "--reveal", store.folder + "/" + id]); }
    function menuAt(x, y, keyed) {
        const a = sheet.area, w = Moves.whole(a), rows = a[2] - a[0] + 1, cols = a[3] - a[1] + 1;
        const p = sheet.mapToItem(page, x, y);
        const acts = [
            { words: Words.tr("Cut"), keys: "Ctrl+X", act: () => copy(true) },
            { words: Words.tr("Copy"), keys: "Ctrl+C", act: () => copy(false) },
            { words: Words.tr("Paste"), keys: "Ctrl+V", act: paste }, null];
        if (!w.rows) acts.push({ words: sheet.single ? Words.tr("Add up the numbers above") : Words.tr("Put the sum under them"), keys: "Alt+=", act: () => total("SUM") }, null);
        if (!w.columns) acts.push({ words: Words.n(rows, "Add a row above", "Add {n} rows above"), act: () => insert(true, false) },
                                  { words: Words.n(rows, "Add a row below", "Add {n} rows below"), act: () => insert(true, true) },
                                  { words: Words.n(rows, "Take the row out", "Take {n} rows out"), act: () => removeLines(true) });
        if (!w.rows) {
            if (!w.columns) acts.push(null);
            acts.push({ words: Words.n(cols, "Add a column before", "Add {n} columns before"), act: () => insert(false, false) },
                      { words: Words.n(cols, "Add a column after", "Add {n} columns after"), act: () => insert(false, true) },
                      { words: Words.n(cols, "Take the column out", "Take {n} columns out"), act: () => removeLines(false) }, null,
                      { words: Words.tr("Sort by {column}, rising", { column: columnName(sheet.col) }), act: () => sort(false) },
                      { words: Words.tr("Sort by {column}, falling", { column: columnName(sheet.col) }), act: () => sort(true) });
            if (w.columns) acts.push({ words: Words.tr("As wide as what is in it"), act: () => sheet.fit(sheet.col) });
        }
        if (w.columns && w.rows) acts.splice(3);
        menu.show(p.x, p.y, acts, keyed);
    }
    function columnName(c) { const h = store.info.heading && store.info.heads ? store.info.heads[c] : ""; return h ? h.replace(/^\[|\]$/g, "") : Words.tr("Column {letter}", { letter: Moves.letters(c) }); }
    function ask(what) {
        if (!finishEdit()) return;
        asking = what;
        if (what === "find") { word.take(); word.selectAll(); seek.restart(); }
        else if (what === "name") { title.text = store.info.name; title.take(); title.selectAll(); }
    }
    function rest() { asking = ""; sheet.found = []; sheet.forceActiveFocus(); }
    property int foundAt: 0
    property int foundAll: 0
    function hunt(by) {
        const all = sheet.found;
        if (!all.length) return;
        foundAt = (foundAt + by + all.length) % all.length;
        const at = all[foundAt];
        sheet.go(at[0], at[1], false);
    }
    Timer {
        id: seek
        interval: Sizes.findPause
        onTriggered: {
            const w = word.text;
            page.store.ask({ do: "find", word: w }, v => {
                if (!v.ok || page.asking !== "find" || w !== word.text) return;
                sheet.found = v.found; page.foundAll = v.count;
                page.foundAt = Math.max(0, v.found.findIndex(f => f[0] > sheet.row || f[0] === sheet.row && f[1] >= sheet.col));
                page.hunt(0);
            });
        }
    }
    readonly property var moreActs: [
        { words: Words.tr("Find in this table"), act: () => page.ask("find") },
        { words: Words.tr("Give it another name"), act: () => page.ask("name") },
        { words: Words.tr("Make a copy"), act: () => { if (page.finishEdit()) page.store.duplicate(page.store.openId); } },
        { words: store && store.info.heading ? Words.tr("The first row is a row like the others") : Words.tr("The first row names the columns"), act: () => page.heading(!store.info.heading) },
        { words: Words.tr("Copy it to a spreadsheet file"), act: () => page.sendTo("ods") },
        { words: Words.tr("Copy its values to a CSV file"), act: () => page.sendTo("csv") },
        { words: Words.tr("Make a table from a file"), act: () => bringing.running = true },
        { words: Words.tr("Show its file"), act: () => page.showFile(page.store.openId) },
        { words: Words.tr("Move it to the Trash"), act: () => page.remove(page.store.openId) }]
    function sendTo(end) { if (!finishEdit()) return; store.send(Quickshell.env("HOME") + "/Downloads/" + store.info.name + "." + end); }
    // Takumi's own chooser (takumi files choose); it prints the path, or nothing when it was put away.
    Process {
        id: bringing
        command: ["takumi", "files", "choose", "--title", Words.tr("Make a table from a file"), "--type", Words.tr("Values"), "csv,tsv,txt,grid"]
        stdout: StdioCollector { onStreamFinished: { const f = this.text.trim(); if (f !== "" && page.finishEdit()) page.store.bring(f); } }
    }

    // The keys that are not a cell's own (Cells.qml has the arrows).
    function keyed(event) {
        const ctrl = !!(event.modifiers & Qt.ControlModifier), shift = !!(event.modifiers & Qt.ShiftModifier), k = event.key;
        let done = true;
        if (ctrl) {
            if (k === Qt.Key_Z) { if (!shift && store.binned !== "") store.putBack(); else store.turnBack(!shift); }
            else if (k === Qt.Key_Y) store.turnBack(false);
            else if (k === Qt.Key_C) copy(false);
            else if (k === Qt.Key_X) copy(true);
            else if (k === Qt.Key_V) paste();
            else if (k === Qt.Key_B) dress({ bold: here && here.l && here.l.bold ? null : true });
            else if (k === Qt.Key_I) dress({ italic: here && here.l && here.l.italic ? null : true });
            else if (k === Qt.Key_D) carry(true);
            else if (k === Qt.Key_R) carry(false);
            else if (k === Qt.Key_A) sheet.all();
            else if (k === Qt.Key_Space) sheet.choose([0, sheet.area[1], Moves.ROWS - 1, sheet.area[3]], false);
            else done = false;
        } else if (k === Qt.Key_Equal && (event.modifiers & Qt.AltModifier)) total("SUM");
        else if (k === Qt.Key_Delete || k === Qt.Key_Backspace) clear();
        else if (k === Qt.Key_Space && shift) sheet.choose([sheet.area[0], 0, sheet.area[2], Moves.COLS - 1], false);
        else if (k === Qt.Key_Escape) { if (!sheet.single) sheet.go(sheet.row, sheet.col, false); store.copied = null; store.hush(); }
        else done = false;
        event.accepted = done;
    }
    Keys.onPressed: event => {
        const ctrl = !!(event.modifiers & Qt.ControlModifier);
        if (event.isAutoRepeat && ctrl) return;
        if (event.key === Qt.Key_Escape && recovery.confirming) {
            recovery.confirming = false;
            page.settle();
            event.accepted = true;
            return;
        }
        if (ctrl && event.key === Qt.Key_N) { page.fresh(); event.accepted = true; }
        else if (ctrl && event.key === Qt.Key_O) { page.look(); event.accepted = true; }
        else if (ctrl && event.key === Qt.Key_F) { if (page.tableShown) page.ask("find"); else page.look(); event.accepted = true; }
        else if (ctrl && event.key === Qt.Key_S) { page.save(); event.accepted = true; }
        else if (event.key === Qt.Key_Escape && search.active) { if (search.text !== "") search.clear(); else if (page.some) { page.atTable = true; page.settle(); } event.accepted = true; }
    }

    // --- What the window's bar says: how large the table is and whether it is kept, what an action said, whose change came in ---
    function who(name) {
        return ({ claude: "Claude Code", codex: "Codex", opencode: "OpenCode", ask: Words.tr("Ask"), hands: Words.tr("Hands"), routine: Words.tr("A routine") })[name] ?? (name ? Words.tr("An agent") : "");   // words: names
    }
    readonly property bool bad: store !== null && store.failed
    function said() {
        if (!store || broken) return "";
        if (store.stuck || sheet.conflict) return "";
        if (sheet.editing) return Words.tr("Editing {cell}", { cell: place.text });
        if (store.said !== "") return store.said;
        if (store.came) {
            const w = who(store.came.who), n = store.came.count;
            return w !== "" ? Words.n(n, "{who} changed {n} cell", "{who} changed {n} cells", { who: w }) : Words.n(n, "{n} cell changed in the file", "{n} cells changed in the file");
        }
        const lines = Math.max(0, (store.info.rows ?? 0) - (store.info.heading ? 1 : 0));      // the headings are no row of it
        if (tableShown) return [store.info.name, Words.n(lines, "{n} row", "{n} rows", { n: Words.count(lines) }), store.unkept ? Words.tr("Keeping…") : Words.tr("Kept")].join(" · ");
        if (!store.loaded || bare) return "";
        return Words.n(store.tables.length, "{n} table", "{n} tables");
    }
    readonly property Component barActions: Component {
        Row {
            visible: !page.broken && !page.bare
            spacing: Style.stepTight
            TextAct { visible: page.store !== null && page.store.binned !== ""; text: Words.tr("Put it back"); onClicked: if (page.finishEdit()) page.store.putBack() }
            TextAct { visible: !page.wide && page.tableShown; text: Words.tr("All tables"); onClicked: page.look() }
            TextAct { visible: page.listShown; strong: true; text: Words.tr("New table"); onClicked: page.fresh() }
            TextAct { visible: page.tableShown; icon: "more"; text: Words.tr("More"); onClicked: { over.anchor = this; over.show(activeFocus); } }
        }
    }

    ReadFailed {
        anchors { left: parent.left; top: parent.top; margins: Sizes.pad }
        visible: page.broken
        title: Words.tr("Grid cannot open its tables")
        why: page.store ? page.store.problem : ""
        onRetry: if (page.finishEdit()) page.store.retry()
    }

    // --- No tables yet ---
    Column {
        visible: page.bare && !page.broken
        anchors.centerIn: parent
        width: Math.min(parent.width - Sizes.pad * 2, Style.space(440))
        spacing: Style.stepGroup
        Label { width: parent.width; font.pixelSize: Style.heading; text: Words.tr("A table that works itself out"); wrapMode: Text.WordWrap; elide: Text.ElideNone }
        Label {
            width: parent.width; wrapMode: Text.WordWrap; elide: Text.ElideNone; lineHeight: 1.25
            dim: Style.textDim
            text: Words.tr("Name your columns, and a formula can say them: ={price} * {count} works out every row. What you make is kept as a plain file in {folder}.",
                           { price: Words.tr("Price"), count: Words.tr("Count"), folder: page.store ? page.store.folder.replace(/^\/home\/[^\/]+\//, "~/") : "" })
        }
        Flow {
            width: parent.width
            spacing: Style.stepItem
            TextAct { strong: true; text: Words.tr("New table"); onClicked: page.fresh() }
            TextAct { text: Words.tr("Start from a budget"); onClicked: page.budget() }
            TextAct { text: Words.tr("Make a table from a file"); onClicked: bringing.running = true }
        }
    }

    // Keep recovery actions and the full error visible even when the title bar has no room.
    Column {
        id: recovery
        visible: sheet.conflict || (page.store !== null && page.store.stuck)
        anchors { left: parent.left; right: parent.right; margins: Style.stepGroup }
        topPadding: Style.stepItem
        bottomPadding: Style.stepItem
        spacing: Style.stepTight
        property bool confirming: false
        onVisibleChanged: confirming = false
        Label {
            width: parent.width
            wrapMode: Text.Wrap
            elide: Text.ElideNone
            color: Theme.dangerText
            text: sheet.conflict ? Words.tr("The table changed. Check the cell before replacing its contents.")
                : recovery.confirming ? Words.tr("Discard unsaved changes and close this table?") : page.store?.writeError ?? ""
        }
        Flow {
            width: parent.width
            spacing: Style.stepTight
            TextAct {
                visible: sheet.conflict
                text: Words.tr("Replace {cell}", { cell: place.text })
                onClicked: { sheet.applyHere(); sheet.forceActiveFocus(); }
            }
            TextAct {
                visible: sheet.conflict
                text: Words.tr("Cancel edit")
                onClicked: { sheet.end(); sheet.forceActiveFocus(); }
            }
            TextAct {
                visible: !sheet.conflict && !recovery.confirming
                text: Words.tr("Try again")
                strong: true
                onClicked: page.save()
            }
            TextAct {
                visible: !sheet.conflict && !recovery.confirming
                text: Words.tr("Make a copy")
                onClicked: if (page.finishEdit()) page.store.duplicate(page.store.openId)
            }
            TextAct {
                visible: !sheet.conflict && recovery.confirming
                text: Words.tr("Cancel")
                onClicked: { recovery.confirming = false; page.settle(); }
            }
            TextAct {
                visible: !sheet.conflict
                text: recovery.confirming ? Words.tr("Discard and close") : Words.tr("Discard…")
                onClicked: {
                    if (!recovery.confirming) recovery.confirming = true;
                    else { sheet.end(); page.store.quit(true); }
                }
            }
        }
    }

    // --- The list ---
    Item {
        id: listPane
        visible: page.listShown
        anchors { top: parent.top; topMargin: Style.stepGroup + page.recoveryHeight; bottom: parent.bottom; left: parent.left; leftMargin: Sizes.pad }
        width: page.wide ? Sizes.listWidth : parent.width - Sizes.pad * 2
        FindBox {
            id: search
            anchors { top: parent.top; left: parent.left; right: parent.right }
            hint: Words.tr("Find a table")
            onTextChanged: { page.acceptWhenReady = false; page.matches = []; page.filterTables(); }
            Keys.onUpPressed: page.move(-1)
            Keys.onDownPressed: page.move(1)
            onAccepted: page.accept()
        }
        ListView {
            id: rows
            anchors { top: search.bottom; topMargin: Style.stepItem; bottom: parent.bottom; left: parent.left; leftMargin: -Sizes.inset; right: parent.right }
            bottomMargin: Sizes.pad
            clip: true
            spacing: Style.rowGap
            boundsBehavior: Flickable.StopAtBounds
            Follow { id: rowFollow; view: rows }
            Fades { view: rows }
            model: page.listed
            delegate: Item {
                id: listedRow
                required property var modelData
                required property int index
                width: ListView.view.width
                height: modelData.table !== null ? Sizes.listRow : Sizes.heading + (index > 0 ? Style.stepItem : 0)
                Label {
                    visible: listedRow.modelData.table === null
                    anchors { left: parent.left; leftMargin: Sizes.inset; bottom: parent.bottom; bottomMargin: Style.stepTight }
                    micro: true
                    text: listedRow.modelData.heading
                }
                TableRow {   // keys: the arrows in the field above, then Enter
                    visible: listedRow.modelData.table !== null
                    anchors.fill: parent
                    table: listedRow.modelData.table ?? ({})
                    when: listedRow.modelData.when ?? ""
                    current: listedRow.modelData.table !== null && listedRow.modelData.table.id === (search.active && search.text !== "" ? page.cursorId : page.store.openId || page.cursorId)
                    onClicked: page.open(listedRow.modelData.table.id)
                    onMenu: { const p = mapToItem(page, Style.space(40), height); page.listMenu(listedRow.modelData.table.id, p.x, p.y); }
                }
            }
        }
        Label {
            anchors { top: rows.top; topMargin: Style.stepGroup; left: parent.left; right: parent.right }
            visible: page.store !== null && page.store.loaded && !page.searching && page.kept.length === 0
            wrapMode: Text.Wrap; elide: Text.ElideNone
            text: Words.tr("Nothing found for “{words}”", { words: search.text.trim() })
        }
    }
    readonly property real recoveryHeight: recovery.visible ? recovery.height : 0
    Rectangle {
        id: divide
        visible: page.wide && page.listShown && page.tableShown
        anchors { top: parent.top; topMargin: page.recoveryHeight; bottom: parent.bottom }
        x: Sizes.pad + Sizes.listWidth + Style.stepBlock
        width: Style.hairline
        color: Theme.tint(Style.lineHair)
    }

    // --- The table ---
    Item {
        id: tablePane
        visible: page.tableShown
        anchors { top: parent.top; topMargin: page.recoveryHeight; bottom: parent.bottom }
        x: divide.visible ? divide.x + divide.width : 0
        width: parent.width - x

        // Where you are, and what the cell holds as it was typed. A press types in it.
        Item {
            id: above
            width: parent.width
            height: Sizes.line
            Label {
                id: place
                anchors { left: parent.left; leftMargin: Style.stepGroup; verticalCenter: parent.verticalCenter }
                width: Sizes.place
                visible: page.asking === ""
                text: Moves.areaName(sheet.editing ? [sheet.row, sheet.col, sheet.row, sheet.col] : sheet.area)
                font.pixelSize: Style.caption
                dim: Style.textDim
            }
            Pressable {   // keys: F2
                id: holds
                visible: page.asking === ""
                anchors { left: place.right; right: lookAct.left; rightMargin: Style.stepItem; verticalCenter: parent.verticalCenter }
                height: parent.height - Style.stepItem
                radius: Style.slotRadius
                scale: 1
                accessibleName: Words.tr("Change the cell") + (words !== "" ? ": " + words : "")
                readonly property string words: sheet.editing ? sheet.text : page.here ? page.here.i ?? page.here.t : ""
                onClicked: { sheet.forceActiveFocus(); if (!sheet.editing) sheet.begin(sheet.typed()); }
                Text {
                    textFormat: Text.PlainText
                    anchors { left: parent.left; right: parent.right; leftMargin: Style.stepItem; rightMargin: Style.stepItem; verticalCenter: parent.verticalCenter }
                    text: holds.words
                    font.family: text[0] === "=" ? Style.monoFamily : Style.uiFamily
                    font.pixelSize: Style.caption
                    color: Theme.foreground
                    elide: Text.ElideRight
                    renderType: Text.NativeRendering
                }
            }
            TypeBox {
                id: word
                visible: page.asking === "find"
                compact: true
                mark: "search"
                clears: true
                hint: Words.tr("Find in this table")
                anchors { left: parent.left; leftMargin: Style.stepItem; right: count.left; rightMargin: Style.stepItem; verticalCenter: parent.verticalCenter }
                onEdited: seek.restart()
                onTextChanged: if (text === "") { sheet.found = []; page.foundAll = 0; }
                onAccepted: page.hunt(1)
                Keys.onUpPressed: page.hunt(-1)
                Keys.onDownPressed: page.hunt(1)
                Keys.onEscapePressed: page.rest()
            }
            Label {
                id: count
                visible: page.asking === "find"
                anchors { right: done.left; rightMargin: Style.stepItem; verticalCenter: parent.verticalCenter }
                font.pixelSize: Style.caption
                dim: Style.textDim
                text: word.text.trim() === "" ? "" : page.foundAll === 0 ? Words.tr("Not in this table") : Words.tr("{n} of {count}", { n: Words.count(page.foundAt + 1), count: Words.count(page.foundAll) })
            }
            TypeBox {
                id: title
                visible: page.asking === "name"
                compact: true
                most: 80
                named: Words.tr("The table’s name")
                anchors { left: parent.left; leftMargin: Style.stepItem; right: done.left; rightMargin: Style.stepItem; verticalCenter: parent.verticalCenter }
                onAccepted: page.name()
                Keys.onEscapePressed: page.rest()
            }
            TextAct {
                id: done
                visible: page.asking !== ""
                anchors { right: parent.right; rightMargin: Style.stepItem; verticalCenter: parent.verticalCenter }
                height: parent.height - Style.stepItem
                text: page.asking === "name" ? Words.tr("Keep the name") : Words.tr("Done")
                onClicked: if (page.asking === "name") page.name(); else page.rest()
            }
            TextAct {
                id: lookAct
                visible: page.asking === ""
                anchors { right: parent.right; rightMargin: Style.stepItem; verticalCenter: parent.verticalCenter }
                height: parent.height - Style.stepItem
                text: Words.tr("Look")
                on: lookCard.open
                onClicked: {
                    if (!page.finishEdit()) return;
                    const p = mapToItem(page, width, height);
                    lookCard.show(p.x, p.y + Style.stepTight, activeFocus);
                }
            }
            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: Style.hairline; color: Theme.tint(Style.lineHair) }
        }

        Cells {
            id: sheet
            store: page.store
            shown: page.shown
            anchors { left: parent.left; right: parent.right; top: above.bottom; bottom: reading.top }
            onEditingChanged: if (editing) {
                page.asking = "";
                page.atTable = true;
                found = [];
                recovery.confirming = false;
            }
            onKeyed: event => page.keyed(event)
            onAsked: (x, y, keyed) => page.menuAt(x, y, keyed)
            onMoved: { page.sum(); if (page.store.failed) page.store.hush(); }
        }

        // What the choice comes to; why a cell has no answer; while a function is typed, what it is given.
        Item {
            id: reading
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
            height: Sizes.reading
            Rectangle { width: parent.width; height: Style.hairline; color: Theme.tint(Style.lineHair) }
            readonly property var call: sheet.editing && sheet.draft ? sheet.draft.call : null
            readonly property var why: !sheet.editing && page.here && page.here.w ? page.here.w : null
            Row {
                id: given
                visible: reading.call !== null
                anchors { left: parent.left; leftMargin: Style.stepGroup; verticalCenter: parent.verticalCenter }
                readonly property var parts: reading.call ? reading.call.how.split(", ").map(w => page.shown(w)) : []
                // The last part said again and again ("…") is the one for every further argument.
                readonly property int at: reading.call ? Math.min(reading.call.at, parts.length - 1) : 0
                Label { text: reading.call ? reading.call.name + "(" : ""; font.pixelSize: Style.caption; dim: Style.textDim; elide: Text.ElideNone }
                Repeater {
                    model: given.parts
                    Label {
                        required property string modelData
                        required property int index
                        text: modelData + (index < given.parts.length - 1 ? ", " : ")")
                        elide: Text.ElideNone
                        font.pixelSize: Style.caption
                        font.weight: index === given.at ? Font.DemiBold : Font.Medium
                        dim: index === given.at ? 1 : Style.textDim
                    }
                }
            }
            Label {
                visible: reading.why !== null && reading.call === null
                anchors { left: parent.left; leftMargin: Style.stepGroup; right: parent.right; rightMargin: Style.stepGroup; verticalCenter: parent.verticalCenter }
                font.pixelSize: Style.caption
                color: Theme.dangerText
                text: reading.why ? page.reason(reading.why) : ""
            }
            Row {
                visible: !sheet.editing && reading.why === null && page.sums !== null && (page.sums.numbers ?? 0) > 1
                anchors { right: parent.right; rightMargin: Style.stepTight; verticalCenter: parent.verticalCenter }
                spacing: 0
                Repeater {
                    model: {
                        const s = page.sums ?? {}, all = [];
                        if (s.sum !== undefined) all.push({ words: Words.tr("Sum"), value: s.sum, put: "SUM" }, { words: Words.tr("Average"), value: s.mean, put: "AVERAGE" });
                        all.push({ words: Words.tr("Least"), value: s.least ?? "", put: "MIN" }, { words: Words.tr("Most"), value: s.most ?? "", put: "MAX" });
                        return tablePane.width > Style.space(520) ? all : all.slice(0, 2);
                    }
                    // Pressed, it is written under the choice as a total that goes on counting.
                    Pressable {   // keys: Alt+= for the sum; the others are typed
                        id: figure
                        required property var modelData
                        required property int index
                        width: pair.implicitWidth + Style.stepItem * 2; height: Sizes.reading - Style.stepSnug
                        radius: Style.slotRadius
                        accessibleName: Words.tr("Put it under them") + ": " + modelData.words + " " + modelData.value
                        onClicked: page.total(modelData.put)
                        Row {
                            id: pair
                            anchors.centerIn: parent
                            spacing: Style.stepSnug
                            Label { text: figure.modelData.words; font.pixelSize: Style.caption; dim: Style.textDim; elide: Text.ElideNone }
                            Label { text: figure.modelData.value; font.pixelSize: Style.caption; font.weight: figure.index === 0 ? Font.DemiBold : Font.Medium; elide: Text.ElideNone }
                        }
                    }
                }
            }
            Label {
                visible: !sheet.editing && reading.why === null && !sheet.single && page.sums !== null
                anchors { left: parent.left; leftMargin: Style.stepGroup; verticalCenter: parent.verticalCenter }
                font.pixelSize: Style.caption
                dim: Style.textDim
                text: page.sums ? Words.n(page.sums.filled, "{n} cell filled", "{n} cells filled") : ""
            }
        }
    }
    // "[places]" is a part that can be left out: its word in the person's language, still in brackets.
    function shown(w) { const m = /^\[(.*)\]$/.exec(w); return m ? "[" + Words.tr(m[1]) + "]" : w === "\u2026" ? w : Words.tr(w); }
    // Why a cell has no answer. How a function is written ("ROUND(number, places)") has its words said too.
    function reason(w) { return Words.tr(w.say, w.with && w.with.how ? Object.assign({}, w.with, { how: w.with.how.split(", ").map(shown).join(", ") }) : w.with); }
    function name() { const n = title.text.trim(); if (n === "") { title.wrong = true; return; } store.rename(n); rest(); }

    LookCard {
        id: lookCard
        look: page.here && page.here.l ? page.here.l : ({})
        form: page.here && page.here.f ? page.here.f : ""
        sign: page.sign
        onDressed: look => page.dress(look)
        onPlain: page.store.change({ do: "plain", areas: sheet.areas })
        onClosed: sheet.forceActiveFocus()
    }
    Menu { id: menu; onClosed: sheet.forceActiveFocus() }
    BarMenu { id: over; acts: page.moreActs; onClosed: Qt.callLater(page.settle) }
}
