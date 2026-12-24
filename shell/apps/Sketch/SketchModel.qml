// What Sketch holds: the parts of the sketch open now and the ones chosen, the steps to undo and redo, its paper, the
// tool, ink and width in hand, where it keeps itself, the recent sketches, and the one verb running. The commands do
// the work (commands/sketch/*, lib/sketch.sh): this writes the sketch's .json as you draw, asks for its picture,
// copies and pastes through them, and says what each verb said.
import QtQuick
import Quickshell
import Quickshell.Io
import "../Look"
import "Ink.js" as Ink

Item {
    id: model
    readonly property string home: Quickshell.env("HOME")
    readonly property string folder: home + "/Pictures/Sketches"

    // --- The sketch ---

    property var items: []
    property var chosen: []          // the parts chosen to move, as indexes into items
    property var undone: []          // earlier states of items, the newest last
    property var redone: []
    property string path: ""         // its .json; empty until the first ink
    property bool changed: false     // not written since the last change
    readonly property bool empty: items.length === 0
    readonly property bool canUndo: undone.length > 0
    readonly property bool canRedo: redone.length > 0

    // Every change is one step to undo; `keep` is what stays chosen after it.
    function change(next, keep) {
        const u = undone.concat([items]);
        undone = u.length > Sizes.undoDepth ? u.slice(u.length - Sizes.undoDepth) : u;
        redone = [];
        items = next;
        chosen = keep || [];
        touched();
    }
    function add(item) { change(items.concat([item])); }
    function replaceAt(i, item) { const n = items.slice(); if (item) n[i] = item; else n.splice(i, 1); change(n); }
    // The parts themselves, not where they were: the sketch may have changed since they were found.
    function removeParts(parts) {
        const n = Ink.without(items, parts);
        if (n !== items) change(n);
    }
    // Said before undo, redo and another sketch: words being written are kept first, in this sketch.
    signal leaving()
    function undo() {
        leaving();
        if (!canUndo) return;
        chosen = [];
        redone = redone.concat([items]);
        items = undone[undone.length - 1];
        undone = undone.slice(0, -1);
        touched();
    }
    function redo() {
        leaving();
        if (!canRedo) return;
        chosen = [];
        undone = undone.concat([items]);
        items = redone[redone.length - 1];
        redone = redone.slice(0, -1);
        touched();
    }
    function touched() {
        if (items.length) named();
        changed = true;
        keeper.restart();
    }
    // Named when its first part comes, or when a picture is pasted, which goes beside it.
    property double lastStamp: 0
    function named() {
        if (path !== "") return;
        lastStamp = Math.max(Date.now(), lastStamp + 1);
        path = folder + "/" + Qt.formatDateTime(new Date(lastStamp), "yyyy-MM-dd HH.mm.ss.zzz") + ".json";
    }

    // --- Choosing parts, and what is done to them: each one step to undo ---

    function chooseAll() { tool = "select"; chosen = items.map((_, i) => i); }
    function chooseNone() { chosen = []; }
    function mapChosen(f) {
        if (!chosen.length) return;
        const c = chosen;
        change(items.map((it, i) => c.indexOf(i) >= 0 ? f(it) : it), c);
    }
    function removeChosen() {
        if (!chosen.length) return;
        const c = chosen;
        change(items.filter((_, i) => c.indexOf(i) < 0));
    }
    function nudge(dx, dy) { mapChosen(it => Ink.moved(it, dx, dy)); }
    // New parts on top, chosen, with the tool that moves them in hand.
    function addParts(parts) {
        if (!parts.length) return;
        const n = items.length;
        tool = "select";
        change(items.concat(parts), parts.map((_, k) => n + k));
    }
    function duplicateChosen() {
        const c = chosen.slice().sort((a, b) => a - b);
        addParts(c.map(i => Ink.moved(items[i], Sizes.copyStep, Sizes.copyStep)));
    }

    // --- The tool, ink, width and paper in hand ---

    property string tool: "pen"      // select, pen, highlighter, eraser, shapes or text
    onToolChanged: if (tool !== "select") chosen = []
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
    // A highlighter in black would only grey the page: with black in hand it is the theme's yellow.
    readonly property string markerColor: ink === 0 ? Theme.hex(Theme.yellow) : inkColor
    // An ink pressed with parts chosen colours them too.
    function setInk(i) {
        ink = i;
        mapChosen(it => Ink.recoloured(it, inks[i].color, i === 0 ? Theme.hex(Theme.yellow) : ""));
    }

    // Fine, medium or bold (0 to 2): a line's width with the pen, the highlighter and shapes, the words' size with
    // Words. Chosen parts take it too. Like the ink, it starts at its first value with each launch.
    property int weight: 1
    readonly property var weightNames: [Words.tr("Line width: fine"), Words.tr("Line width: medium"), Words.tr("Line width: bold")]
    readonly property var sizeNames: [Words.tr("Words size: small"), Words.tr("Words size: medium"), Words.tr("Words size: large")]
    function setWeight(w) {
        w = Math.max(0, Math.min(2, w));
        if (w === weight && !chosen.length) return;
        weight = w;
        mapChosen(it => Ink.restyled(it, w));
    }
    function widthFor(t) { return Ink.widths[t === "highlighter" ? "highlighter" : t === "shapes" ? "shapes" : "pen"][weight]; }
    readonly property real textSize: Ink.widths.text[weight]

    // The paper under the ink: plain, dots, squares or lines. Kept with the sketch, never drawn in its picture; a new
    // sketch takes the last one chosen. Not a step to undo: it changes no ink.
    property string paper: "dots"
    function setPaper(p) {
        if (p === paper || Ink.papers.indexOf(p) < 0) return;
        paper = p;
        if (path !== "") { changed = true; keeper.restart(); }
    }

    // --- Kept as you draw: the .json written, then its picture drawn beside it ---

    Timer { id: keeper; interval: Sizes.saveAfter; onTriggered: model.keep() }
    FileView {
        id: writer
        property bool failed: false
        preload: false
        blockWrites: true
        printErrors: false
        onSaveFailed: writer.failed = true
    }
    // Whether its .json is on disk: a sketch emptied before it was ever written is not written empty, but one written
    // before is, emptied (by undo too), so its strokes do not come back when it opens again.
    property bool written: false
    function keep() {
        keeper.stop();
        if (!changed || path === "") return true;
        if (items.length === 0 && !written) return true;
        // FileView compares against its last bytes, including a failed write.
        // Reset the path so a retry or an identical second sheet writes again.
        const payload = JSON.stringify({ takumi: "sketch", version: 2, paper: paper, items: items }) + "\n";
        writer.path = "";
        writer.path = path;
        writer.failed = false;
        writer.setText(payload);
        // Check the committed file independently. Some versions log an
        // atomic rename failure without emitting saveFailed.
        reader.path = "";
        reader.path = path;
        if (writer.failed || reader.text() !== payload) {
            say(Words.tr("Could not save this sketch. Check the folder and available space."), true);
            return false;
        }
        written = true;
        changed = false;
        draw(path);
        return true;
    }
    // Its picture drawn, one sketch at a time; each queued with its own path, so the sketch written before another
    // opened gets its picture too.
    function draw(json) {
        if (!drawer.running) { drawer.drawing = json; drawer.command = ["takumi", "sketch", "render", json]; drawer.running = true; }
        else if (drawer.queue.indexOf(json) < 0) drawer.queue = drawer.queue.concat([json]);
    }
    // Closing: kept, and the pictures still to draw drawn by processes of their own, which outlive the window.
    function finish() {
        if (!keep()) return false;
        const todo = drawer.queue.slice();
        if (drawer.running && todo.indexOf(drawer.drawing) < 0) todo.unshift(drawer.drawing);
        for (const json of todo) Quickshell.execDetached(["takumi", "sketch", "render", json]);
        return true;
    }
    Process {
        id: drawer
        property string drawing: ""      // the sketch whose picture is being drawn
        property var queue: []           // the sketches written since, waiting
        onExited: (code, status) => {
            if (queue.length) {
                const next = queue[0];
                queue = queue.slice(1);
                drawing = next;
                command = ["takumi", "sketch", "render", next];
                running = true;
                return;
            }
            drawing = "";
            model.refresh();
        }
    }

    // --- Opening another ---

    FileView { id: reader; blockLoading: true; printErrors: false; preload: false }
    function open(json) {
        if (json === "" || json === path) return;
        leaving();
        if (!keep()) return;
        reader.path = json;
        reader.reload();
        let parsed = null;
        try { parsed = JSON.parse(reader.text()); } catch (e) { parsed = null; }
        if (!parsed || parsed.takumi !== "sketch" || !Array.isArray(parsed.items)) { say(Words.tr("That sketch could not be read"), true); return; }
        items = parsed.items; chosen = []; undone = []; redone = []; path = json; changed = false; written = true;
        paper = Ink.papers.indexOf(parsed.paper) >= 0 ? parsed.paper : "dots";
        opened();
    }
    function fresh() {
        leaving();
        if (!keep()) return;
        items = []; chosen = []; undone = []; redone = []; path = ""; changed = false; written = false;
        opened();
    }
    signal opened()
    onOpened: { pasted = 0; pastedLast = ""; paster.destination = ""; asking = ""; }

    // --- Pictures, and parts copied and pasted ---

    readonly property string where: path.replace(/\/[^\/]*$/, "")    // the folder its pictures are named from
    function pictureUrl(src) { return Ink.fileUrl(src.charAt(0) === "/" ? src : where + "/" + src); }

    // Chosen parts go on the clipboard as Sketch's own (takumi sketch copy --parts), their pictures named in full, so
    // they paste into this sketch or another. With none chosen, Copy is the sketch as a picture.
    function copyChosen() {
        if (!chosen.length) { act("copy"); return; }
        if (clipper.running) return;
        const c = chosen.slice().sort((a, b) => a - b);
        clipper.parts = JSON.stringify(c.map(i => items[i]).map(it => it.kind === "image" && it.src.charAt(0) !== "/" ? Object.assign({}, it, { src: where + "/" + it.src }) : it));
        clipper.count = c.length;
        clipper.lines = [];
        clipper.running = true;
    }
    Process {
        id: clipper
        property string parts: "[]"
        property int count: 0
        property var lines: []
        command: ["takumi", "sketch", "copy", "--parts"]
        stdinEnabled: true
        stdout: SplitParser { onRead: line => clipper.lines.push(line) }
        stderr: SplitParser { onRead: line => clipper.lines.push(line) }
        onStarted: { clipper.write(clipper.parts); clipper.stdinEnabled = false; }
        onExited: (code, status) => {
            clipper.stdinEnabled = true;
            if (code === 0) model.say(Words.n(clipper.count, "Copied {n} part", "Copied {n} parts"));
            else model.say(model.last(clipper.lines, Words.tr("Nothing could be copied")), true);
        }
    }

    // paste(view, at, files): what the clipboard holds (Sketch's own parts, or a picture), or picture files let go on
    // the window, made part of this sketch; takumi sketch paste copies pictures in beside it. view is the paper in
    // sight, [x0, y0, x1, y1]; at, where files were let go, or null. The same parts pasted again step down and across.
    property int pasted: 0
    property string pastedLast: ""
    function paste(view, at, files) {
        if (paster.running) return;
        named();
        paster.destination = path;
        paster.lines = []; paster.view = view; paster.at = at;
        paster.command = ["takumi", "sketch", "paste", path].concat(files || []);
        paster.running = true;
    }
    Process {
        id: paster
        property string destination: ""
        property var lines: []
        property var view: [0, 0, 0, 0]
        property var at: null
        stdout: SplitParser { onRead: line => paster.lines.push(line) }
        stderr: SplitParser { onRead: line => paster.lines.push(line) }
        onExited: (code, status) => {
            if (!destination || destination !== model.path) return;
            if (code !== 0) { model.say(model.last(paster.lines, Words.tr("Nothing could be pasted")), code !== 3); return; }
            model.place(paster.lines, paster.view, paster.at);
        }
    }
    function place(lines, view, at) {
        const vw = view[2] - view[0], vh = view[3] - view[1];
        const mid = at || [(view[0] + view[2]) / 2, (view[1] + view[3]) / 2];
        const parts = [];
        let n = 0;
        for (const line of lines) {
            const f = line.split("\t");
            if (f[0] === "picture" && f.length >= 4) {
                // As large as it is, or smaller, to fit well inside the paper in sight.
                const w = Number(f[2]), h = Number(f[3]);
                if (!(w > 0 && h > 0)) continue;
                const k = Math.min(1, vw * Sizes.pictureRoom / w, vh * Sizes.pictureRoom / h);
                const sw = Ink.r1(w * k), sh = Ink.r1(h * k), step = n++ * Sizes.copyStep;
                parts.push({ kind: "image", src: f[1], at: [Ink.r1(mid[0] - sw / 2 + step), Ink.r1(mid[1] - sh / 2 + step)], size: [sw, sh] });
            } else if (f[0] === "parts" && f.length >= 2) {
                const text = f.slice(1).join("\t");
                let got = [];
                try { got = JSON.parse(text); } catch (e) { got = []; }
                if (!Array.isArray(got) || !got.length) continue;
                // The same parts pasted again step down and across; parts from out of sight come to the middle.
                pasted = text === pastedLast ? pasted + 1 : 1;
                pastedLast = text;
                const b = Ink.boxOf(got, got.map((_, i) => i));
                let dx = Sizes.copyStep * pasted, dy = dx;
                if (b[2] + dx < view[0] || b[0] + dx > view[2] || b[3] + dy < view[1] || b[1] + dy > view[3]) {
                    dx = Ink.r1(mid[0] - (b[0] + b[2]) / 2); dy = Ink.r1(mid[1] - (b[1] + b[3]) / 2);
                }
                for (const it of got) parts.push(Ink.moved(it, dx, dy));
            }
        }
        if (parts.length) addParts(parts);
        else say(Words.tr("Nothing could be pasted"));
    }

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
            : Words.date(d, "d MMM") + " " + time;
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
        if (!keep()) return;
        worker.lines = []; worker.then = then;
        busy = doing; say(doing);
        worker.command = argv;
        worker.running = true;
    }
    function last(lines, fallback) { return lines.length ? lines[lines.length - 1] : fallback; }
    function plain(code, lines, fallback) {
        if (code === 3 && !lines.length) { said = ""; return; }
        say(last(lines, code === 0 ? fallback : Words.tr("That did not work")), code !== 0 && code !== 3);
    }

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
        const source = path;
        run(Words.tr("Making it your signature…"), ["takumi", "sketch", "signature", source].concat(replace ? ["--replace"] : []), (c, l) => {
            if (path !== source) { said = ""; return; }
            if (c === 4) { asking = "signature"; said = ""; return; }
            plain(c, l, Words.tr("This sketch is your signature now"));
        });
    }

    Component.onCompleted: refresh()
}
