// What Sketch holds: the parts of the sketch open now, the steps to undo and redo, the tool and ink in hand, where it
// keeps itself, the recent sketches, and the one verb running. The commands do the work (commands/sketch/*,
// lib/sketch.sh): this writes the sketch's .json as you draw, asks for its picture, and says what each verb said.
import QtQuick
import Quickshell
import Quickshell.Io
import "../Look"

Item {
    id: model
    readonly property string home: Quickshell.env("HOME")
    readonly property string folder: home + "/Pictures/Sketches"

    // --- The sketch ---

    property var items: []
    property var undone: []          // earlier states of items, the newest last
    property var redone: []
    property string path: ""         // its .json; empty until the first ink
    property bool changed: false     // not written since the last change
    readonly property bool empty: items.length === 0
    readonly property bool canUndo: undone.length > 0
    readonly property bool canRedo: redone.length > 0

    function change(next) {
        const u = undone.concat([items]);
        undone = u.length > Sizes.undoDepth ? u.slice(u.length - Sizes.undoDepth) : u;
        redone = [];
        items = next;
        touched();
    }
    function add(item) { change(items.concat([item])); }
    function replaceAt(i, item) { const n = items.slice(); if (item) n[i] = item; else n.splice(i, 1); change(n); }
    function removeAll(indexes) {
        if (!indexes.length) return;
        change(items.filter((_, i) => indexes.indexOf(i) < 0));
    }
    function undo() {
        if (!canUndo) return;
        redone = redone.concat([items]);
        items = undone[undone.length - 1];
        undone = undone.slice(0, -1);
        touched();
    }
    function redo() {
        if (!canRedo) return;
        undone = undone.concat([items]);
        items = redone[redone.length - 1];
        redone = redone.slice(0, -1);
        touched();
    }
    function touched() {
        if (path === "" && items.length) path = folder + "/" + Qt.formatDateTime(new Date(), "yyyy-MM-dd HH.mm.ss") + ".json";
        changed = true;
        keeper.restart();
    }

    // --- The tool and ink in hand ---

    property string tool: "pen"      // pen, highlighter, eraser, shapes or text
    property int ink: 0
    // Black, then three of the theme's colours deepened until they read on white paper. Kept in the sketch as they
    // were when drawn: a new theme does not recolour old sketches.
    function deepen(c) {
        let col = c;
        for (let i = 0; i < 10 && 0.2126 * col.r + 0.7152 * col.g + 0.0722 * col.b > 0.34; i++) col = Qt.darker(col, 1.15);
        return Theme.hex(col);
    }
    readonly property var inks: [
        { name: Words.tr("Black"), color: Theme.hex(Theme.codeInk) },
        { name: Words.tr("Blue"), color: deepen(Theme.blue) },
        { name: Words.tr("Green"), color: deepen(Theme.green) },
        { name: Words.tr("Violet"), color: deepen(Theme.magenta) }
    ]
    readonly property string inkColor: inks[ink].color

    // --- Kept as you draw: the .json written, then its picture drawn beside it ---

    Timer { id: keeper; interval: Sizes.saveAfter; onTriggered: model.keep() }
    FileView {
        id: writer
        preload: false
        blockWrites: true
        printErrors: false
    }
    function keep() {
        keeper.stop();
        if (!changed || path === "") return true;
        if (items.length === 0 && undone.length === 0) return true;
        writer.path = path;
        writer.setText(JSON.stringify({ takumi: "sketch", version: 1, items: items }) + "\n");
        changed = false;
        if (!drawer.running) drawer.running = true; else drawer.again = true;
        return true;
    }
    // Closing: kept, and its picture drawn by a process of its own, which outlives the window.
    function finish() {
        const wrote = changed && path !== "";
        keep();
        if (wrote || drawer.running) Quickshell.execDetached(["takumi", "sketch", "render", path]);
    }
    Process {
        id: drawer
        property bool again: false
        command: ["takumi", "sketch", "render", model.path]
        onExited: (code, status) => {
            if (again) { again = false; running = true; return; }
            model.refresh();
        }
    }

    // --- Opening another ---

    FileView { id: reader; blockLoading: true; printErrors: false; preload: false }
    function open(json) {
        if (json === "" || json === path) return;
        keep();
        reader.path = json;
        reader.reload();
        let parsed = null;
        try { parsed = JSON.parse(reader.text()); } catch (e) { parsed = null; }
        if (!parsed || parsed.takumi !== "sketch" || !Array.isArray(parsed.items)) { say(Words.tr("That sketch could not be read"), true); return; }
        items = parsed.items; undone = []; redone = []; path = json; changed = false;
        opened();
    }
    function fresh() {
        keep();
        items = []; undone = []; redone = []; path = ""; changed = false;
        opened();
    }
    signal opened()

    // --- The recent sketches ---

    property var recent: []          // { json, png, at, parts }
    Process {
        id: lister
        property var lines: []
        command: ["takumi", "sketch", "list"]
        stdout: SplitParser { onRead: line => lister.lines.push(line) }
        onExited: (code, status) => {
            if (code !== 0) return;
            model.recent = lister.lines.map(l => l.split("\t")).filter(f => f.length >= 4)
                .map(f => ({ json: f[0], png: f[1], at: Number(f[2]) * 1000, parts: Number(f[3]) }));
        }
    }
    function refresh() { if (lister.running) return; lister.lines = []; lister.running = true; }
    // "Today 14:02", "Yesterday 09:10", "3 Dec 18:40".
    function when(ms) {
        const d = new Date(ms), now = new Date();
        const day = x => new Date(x.getFullYear(), x.getMonth(), x.getDate()).getTime();
        const ago = Math.round((day(now) - day(d)) / 86400000);
        const time = Style.formatTime(d);
        return ago === 0 ? Words.tr("Today {time}", { time: time }) : ago === 1 ? Words.tr("Yesterday {time}", { time: time })
            : Qt.formatDate(d, "d MMM") + " " + time;
    }

    // --- Using it ---

    property string busy: ""
    property string said: ""
    property bool saidBad: false
    property string asking: ""       // "signature": a saved one would be replaced; waits on a yes
    Timer { id: saidTimer; interval: Sizes.saidFor; onTriggered: model.said = "" }
    function say(words, bad) { said = words; saidBad = !!bad; saidTimer.restart(); }

    Process {
        id: worker
        property var lines: []
        property var then: null
        stdout: SplitParser { onRead: line => worker.lines.push(line) }
        stderr: SplitParser { onRead: line => worker.lines.push(line) }
        onExited: (code, status) => {
            const t = worker.then;
            worker.then = null;
            model.busy = "";
            if (t) t(code, worker.lines.filter(l => l.trim()));
        }
    }
    function run(doing, argv, then) {
        if (worker.running) { say(Words.tr("One thing at a time: {doing} first", { doing: busy.replace(/…$/, "").toLowerCase() })); return; }
        keep();
        worker.lines = []; worker.then = then;
        busy = doing; say(doing);
        worker.command = argv;
        worker.running = true;
    }
    function last(lines, fallback) { return lines.length ? lines[lines.length - 1] : fallback; }
    function plain(code, lines, fallback) { say(last(lines, fallback), code !== 0 && code !== 3); }

    readonly property string why: empty ? Words.tr("Draw something first") : ""
    function act(verb) {
        if (empty) { say(Words.tr("Draw something first")); return; }
        asking = "";
        switch (verb) {
        case "copy": run(Words.tr("Copying…"), ["takumi", "sketch", "copy", path], (c, l) => plain(c, l, Words.tr("Copied"))); break;
        case "png": run(Words.tr("Choosing where…"), ["takumi", "sketch", "save", path, "png"], (c, l) => plain(c, l, Words.tr("Saved"))); break;
        case "pdf": run(Words.tr("Choosing where…"), ["takumi", "sketch", "save", path, "pdf"], (c, l) => plain(c, l, Words.tr("Saved"))); break;
        case "phone": run(Words.tr("Sending to your phone…"), ["takumi", "sketch", "send", path, "phone"], (c, l) => plain(c, l, Words.tr("Sent"))); break;
        case "nearby": run(Words.tr("Opening LocalSend…"), ["takumi", "sketch", "send", path, "nearby"], (c, l) => plain(c, l, Words.tr("LocalSend is open: choose who gets it"))); break;
        case "stamp": run(Words.tr("Asking the Core…"), ["takumi", "sketch", "stamp", path], (c, l) => plain(c, l, Words.tr("The Core asks which PDF"))); break;
        case "signature": signature(false); break;
        }
    }
    function signature(replace) {
        asking = "";
        run(Words.tr("Making it your signature…"), ["takumi", "sketch", "signature", path].concat(replace ? ["--replace"] : []), (c, l) => {
            if (c === 4) { asking = "signature"; said = ""; return; }
            plain(c, l, Words.tr("This sketch is your signature now"));
        });
    }

    Component.onCompleted: refresh()
}
