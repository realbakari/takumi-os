// Grid's state: the tables in the folder, the one that is open, cell by cell as the engine shows it, and what the last
// action said. The engine (takumi grid serve, lib/grid/engine.py) reads, works out and writes; this sends it a request
// a line and takes its answers in order. It is told of every change to the open file, so what a command or an agent
// writes there appears here. See docs/grid.md.
import QtQuick
import Quickshell
import Quickshell.Io
import "../Look"

Scope {
    id: store

    property var tables: []                  // id, name, modified, excerpt, rows, cols, problem
    property string folder: ""
    property bool loaded: false
    property string problem: ""              // why the engine or the folder cannot be read
    property string openId: ""
    property var info: ({})                  // name, heading, heads, rows, cols, widths, back, again
    property var cells: ({})                 // "r,c": { t what it shows, k its kind, i what was typed, l its look, f its form, w why not, p a line, v its number }
    property int turn: 0                     // goes up with every change to cells: what draws them reads it
    property var waiting: null               // a cell just typed, shown as typed until the engine has worked it out
    property bool unkept: false              // a change is on its way to the file
    property string said: ""
    property bool failed: false
    property var came: null                  // what another hand changed: { who, count, cells }
    property var copied: null                // what was copied or cut, outlined until it is pasted or something else is done
    property string binned: ""               // the table just put in the Trash, for as long as it can be put back at once
    property bool leaving: false
    property bool stuck: false               // the file could not be written, and the person was told
    property string writeError: ""
    property var afterEdit: null
    property bool switching: false
    signal opened(bool made)
    signal changed(var area)                 // undo, redo or a paste: the cells it touched
    signal readyToQuit()                     // everything is kept: the window may go

    function at(r, c) { return cells[r + "," + c]; }
    function filled(r, c) { const v = cells[r + "," + c]; return v !== undefined && v.t !== ""; }
    function typed(r, c) { const v = cells[r + "," + c]; return v === undefined ? "" : v.i ?? v.t; }

    // --- The engine: requests in order, each answer to the one that asked ---
    property int count: 0
    property var asked: ({})
    property var queue: []
    function ask(request, then) {
        request.n = ++count;
        asked[request.n] = then ?? null;
        const line = JSON.stringify(request) + "\n";
        if (engine.running) engine.write(line); else { queue.push(line); engine.running = true; }
    }
    Process {
        id: engine
        command: ["takumi", "grid", "serve"]
        running: true
        stdinEnabled: true
        onStarted: { for (const l of store.queue) write(l); store.queue = []; }
        stdout: SplitParser { onRead: line => store.hear(line) }
        stderr: StdioCollector { id: engineErr }
        onExited: {
            if (store.leaving) { store.readyToQuit(); return; }
            // It fell over: the file has all but the last moment's typing. The table is opened again, once in a while.
            store.asked = ({}); store.waiting = null; store.afterEdit = null; store.switching = false;
            store.cancelCopy(); store.pasting = false; store.afterPaste = null;
            if (falls.running) { store.problem = (engineErr.text || "").trim().split("\n").pop() || Words.tr("Grid stopped working"); return; }
            falls.restart();
            const id = store.openId;
            store.openId = "";
            store.list();
            if (id !== "") store.open(id);
        }
    }
    Timer { id: falls; interval: Sizes.poll }
    function retry() { problem = ""; list(); if (openId !== "") visit({ do: "open", id: openId }); }

    function hear(line) {
        let v = null;
        try { v = JSON.parse(line); } catch (e) { return; }
        if (v.kept !== undefined) {
            unkept = !v.kept; stuck = !v.kept;
            if (v.kept) {
                if (writeError !== "") { said = ""; failed = false; writeError = ""; }
                list();
            } else { say(v, true); writeError = said; }
        }
        if (v.n !== undefined && v.n !== null) {
            const then = asked[v.n];
            delete asked[v.n];
            if (waiting !== null && v.n >= waiting.n) { waiting = null; turn++; }
            if (!v.ok) say(v, true); else if (v.say) say(v, false);
            take(v);
            if (then) then(v);
            if (afterEdit && waiting === null) {
                const next = afterEdit;
                afterEdit = null;
                next();
            }
        } else take(v);
    }
    function take(v) {
        if (v.binned) binned = v.binned; else if (v.whole) { if (binned !== "") hush(); binned = ""; }
        if (v.shut) { stuck = false; writeError = ""; unkept = false; openId = ""; info = ({}); cells = ({}); came = null; cancelCopy(); turn++; list(); return; }
        if (v.binned) list();
        if (!v.info) return;
        if (v.whole) { cells = v.cells; came = null; cancelCopy(); stuck = false; writeError = ""; unkept = false; if (!v.say) { said = ""; failed = false; } }
        else {
            for (const k in v.cells) cells[k] = v.cells[k];
            for (const k of v.gone) delete cells[k];
        }
        info = v.info;
        turn++;
        if (v.whole) { openId = v.info.id; opened(v.made === true); list(); }
        else if (v.renamed || v.info.id !== openId) { openId = v.info.id; list(); }      // named anew here, or by another hand
        if (v.came && (v.came.count > 0 || v.came.moves)) { came = v.came; marked.restart(); }
    }
    Timer { id: marked; interval: Sizes.shown; onTriggered: store.came = null }

    function tell(words) { said = words; failed = false; quiet.restart(); }   // words of the window itself, said already
    function say(v, bad) { said = v.say ? Words.tr(v.say, v.with ?? {}) : ""; failed = bad; if (!bad) quiet.restart(); else quiet.stop(); }
    function hush() { if (said !== "" && !stuck) { said = ""; failed = false; } }
    Timer { id: quiet; interval: Sizes.hush; onTriggered: if (!store.failed) store.said = "" }

    // --- What the window asks for ---
    property string listed: ""
    function list() {
        ask({ do: "list" }, v => {
            if (!v.ok) { problem = said; return; }
            folder = v.folder;
            const now = JSON.stringify(v.list);
            if (now !== listed) { listed = now; tables = v.list; }
            loaded = true; problem = "";
        });
    }
    // A rejected cell edit returns to the editor. Do not queue a switch behind it in the engine.
    function visit(request, then) {
        if (switching || leaving) return;
        if (waiting) { afterEdit = () => visit(request, then); return; }
        if (afterCopy || pasting) { afterPaste = () => visit(request, then); return; }
        switching = true;
        ask(request, v => {
            switching = false;
            if (v.ok && then) then();
        });
    }
    function save() { visit({ do: "save" }, () => unkept = false); }
    function open(id, keepBin) {
        if (id === openId) return;
        const bin = keepBin ? binned : "";
        visit({ do: "open", id: id }, () => binned = bin);
    }
    function fresh(start) { visit(Object.assign({ do: "new", name: Words.tr("Table") }, start ?? {})); }
    function bring(file) { visit({ do: "import", file: file }); }
    function change(request, then) {
        hush(); came = null; binned = "";
        // Only the live cut outline authorizes moving cells. The engine can
        // still have a matching clipboard snapshot after Escape or an edit.
        if (request.do === "paste") request.move = !!copied?.cut;
        if (request.do !== "paste" || request.move) cancelCopy();
        unkept = true;
        ask(request, v => { if (!v.ok || v.missed || v.owed === false) unkept = stuck; if (then) then(v); });
    }
    function put(r, c, text, then) {
        waiting = { key: r + "," + c, t: text, n: count + 1 };
        turn++;
        change({ do: "set", revision: info.revision, at: [r, c], rows: [[text]] }, v => {
            if (!v.ok || v.missed) afterEdit = null;
            if (then) then(v);
        });
    }
    function turnBack(back) { if (back ? info.back : info.again) change({ do: back ? "undo" : "redo" }, v => { if (v.area) changed(v.area); }); }
    function rename(name) { ask({ do: "rename", name: name }); }
    function remove(id) { visit({ do: "remove", id: id }); }
    function putBack() { if (binned !== "") visit({ do: "unremove" }); }
    function duplicate(id) { visit({ do: "duplicate", id: id }); }
    function send(file) { ask({ do: "export", file: file }); }
    property int copyTurn: 0
    property bool copying: false
    property var afterCopy: null
    property bool pasting: false
    property var afterPaste: null
    function cancelCopy() {
        copyTurn++; copied = null; clip.pending = null; copying = false;
        if (afterCopy) { afterCopy = null; afterPaste = null; }
    }
    function copy(area, cut, then) {
        cancelCopy();
        copying = true;
        const turn = copyTurn;
        ask({ do: "copy", area: area, cut: cut }, v => {
            if (turn !== copyTurn) return;
            if (!v.ok) { cancelCopy(); return; }
            clip.pending = { turn, area, cut, then, value: v.copied };
            publishCopy();
        });
    }
    // Ctrl+V may arrive before either the engine or the clipboard answers
    // Ctrl+X. Never paste whatever text happened to be there previously.
    function paste(areas, then) {
        if (switching || leaving || pasting) return;
        const revision = info.revision;
        const apply = text => {
            const next = afterPaste;
            afterPaste = null;
            if (!text) { if (next) next(); return; }
            pasting = true;
            change({ do: "paste", areas, text, revision }, v => {
                pasting = false;
                const moveOn = afterPaste || next;
                afterPaste = null;
                if (then) then(v);
                if (moveOn && v.ok && !v.missed) moveOn();
            });
        };
        if (copying) afterCopy = apply;
        else apply(Quickshell.clipboardText);
    }
    function publishCopy() {
        if (clip.running || !clip.pending) return;
        clip.job = clip.pending;
        clip.pending = null;
        clip.running = true;
    }
    function copyFinished(code) {
        const job = clip.job;
        clip.job = null;
        if (job && job.turn === copyTurn) {
            const pasteNext = afterCopy;
            copying = false; afterCopy = null;
            if (code !== 0) {
                if (pasteNext) afterPaste = null;
                say({say: "Could not copy"}, true);
            }
            else {
                copied = { area: job.area, cut: job.cut };
                if (job.then) job.then();
                if (pasteNext) pasteNext(job.value);
            }
        }
        publishCopy();
    }
    function quit(discard) {
        if (leaving) return;
        if (!engine.running) { readyToQuit(); return; }
        visit({ do: "close", leave: discard === true }, () => { leaving = true; engine.stdinEnabled = false; giveUp.start(); });
    }
    // The engine ends when its input does; a window never waits long for it.
    Timer { id: giveUp; interval: 1500; onTriggered: store.readyToQuit() }

    // What is copied outlives the window: wl-copy holds it.
    Process {
        id: clip
        property var job: null
        property var pending: null
        command: ["env", "wl-copy"]
        stdinEnabled: true
        onStarted: { write(job.value); stdinEnabled = false; }
        onExited: code => { stdinEnabled = true; store.copyFinished(code); }
    }

    // --- What changes outside: the open file, the folder now and then, and the day ---
    property string day: new Date().toDateString()
    property bool astray: false              // the file is gone or spoilt, and the person was told
    function look() { if (openId !== "") ask({ do: "look" }, v => { if (!v.ok) astray = true; else if (astray) { astray = false; hush(); } }); }
    FileView {
        path: store.openId !== "" && store.folder !== "" ? store.folder + "/" + store.openId : ""
        watchChanges: true
        preload: false
        printErrors: false
        onFileChanged: store.look()
    }
    Timer { interval: Sizes.glance; repeat: true; running: Qt.application.state === Qt.ApplicationActive && store.openId !== ""; onTriggered: store.look() }
    Timer {
        interval: Sizes.poll; repeat: true; running: true; triggeredOnStart: true
        onTriggered: {
            store.list();
            const now = new Date().toDateString();
            if (now !== store.day) { store.day = now; if (store.openId !== "") store.ask({ do: "tick" }); }
        }
    }
}
