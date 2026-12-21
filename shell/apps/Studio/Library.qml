// What Capture Studio knows: the captures (takumi studio list), grouped by day, newest first; which one is
// selected; and the one verb running. The commands do the work (commands/studio/*, lib/studio.sh); this reads what
// they print. See docs/capture.md, "Capture Studio".
import QtQuick
import Quickshell
import Quickshell.Io
import "../Look"

Item {
    id: lib
    visible: false

    property var captures: []          // newest first: {path, kind, epoch, bytes, thumb, w, h, seconds}
    property var byPath: ({})
    property var where: ({})           // path -> [day, index] in days
    property bool loaded: false
    property bool readFailed: false    // the first listing failed: the window says so, with Try again
    property string readWhy: ""
    property bool recording: false     // a recording runs: its file joins when it is saved
    property string selected: ""
    property var current: null         // the selected capture
    property int columns: 1            // tiles in a row, for the arrow keys
    property string signature: ""
    property var tried: ({})           // paths --make has had a go at, so a file it cannot read is not tried forever
    property bool watchNew: false      // select the next capture that arrives (one we asked for)
    property string wanted: ""         // a capture to select once it is listed (takumi studio open <file>, a screenshot taken)
    readonly property ListModel days: ListModel {}
    readonly property real totalBytes: captures.reduce((s, c) => s + c.bytes, 0)

    // What the last verb said, and whether it went wrong (said in red only then).
    property string said: ""
    property bool saidBad: false
    property string busy: ""           // the verb running

    function say(text, bad) { said = text; saidBad = !!bad; saidTimer.restart(); }
    Timer { id: saidTimer; interval: Sizes.saidFor; onTriggered: if (!lib.busy) lib.said = "" }

    // --- Reading the library ---

    function refresh() { if (!lister.running) lister.running = true; }
    Process {
        id: lister
        property var lines: []
        command: ["takumi", "studio", "list"]
        onStarted: lines = []
        stdout: SplitParser { onRead: line => lister.lines.push(line) }
        stderr: StdioCollector { id: listerErr }
        onExited: (code, status) => {
            if (code === 0) { lib.apply(lister.lines); lib.readFailed = false; }
            else if (!lib.loaded) { lib.readFailed = true; lib.readWhy = (listerErr.text || "").trim().split("\n")[0]; }
        }
    }
    // The small pictures and measures still missing, made one by one; each line replaces the capture's.
    Process {
        id: maker
        command: ["takumi", "studio", "list", "--make"]
        stdout: SplitParser { onRead: line => lib.improve(line) }
    }

    function parse(line) {
        const f = line.split("\t");
        if (f.length < 8 || f[0] === "#") return null;
        return { path: f[0], kind: f[1], epoch: Number(f[2]) || 0, bytes: Number(f[3]) || 0, thumb: f[4],
                 w: Number(f[5]) || 0, h: Number(f[6]) || 0, seconds: f[7] === "" ? -1 : (Number(f[7]) || 0) };
    }

    function apply(lines) {
        const list = [];
        let rec = false;
        for (const l of lines) {
            const f = l.split("\t");
            if (f[0] === "#") { if (f[1] === "recording") rec = f[2] === "1"; continue; }
            const c = parse(l);
            if (c) list.push(c);
        }
        recording = rec;
        const sig = list.map(c => c.path + "|" + c.epoch + "|" + c.bytes).join("\n");
        if (sig !== signature) {
            const before = byPath, first = !loaded;
            const fresh = first ? [] : list.filter(c => !before[c.path]);
            signature = sig;
            rebuild(list);
            if (wanted && byPath[wanted]) { select(wanted); wanted = ""; watchNew = false; }
            else if (fresh.length && watchNew) { select(fresh[0].path); watchNew = false; }
            else if (!byPath[selected]) select(list.length ? list[0].path : "");
            else current = byPath[selected];
        } else if (wanted && byPath[wanted]) { select(wanted); wanted = ""; }
        loaded = true;
        if (!maker.running && list.some(c => (!c.thumb || !c.w) && !tried[c.path])) {
            for (const c of list) tried[c.path] = true;
            maker.running = true;
        }
    }

    function improve(line) {
        const c = parse(line);
        if (!c || !byPath[c.path] || !where[c.path]) return;
        const old = byPath[c.path];
        if (old.thumb === c.thumb && old.w === c.w && old.seconds === c.seconds) return;
        old.thumb = c.thumb; old.w = c.w; old.h = c.h; old.seconds = c.seconds;
        const at = where[c.path], items = days.get(at[0]).items;
        items.setProperty(at[1], "thumb", c.thumb);
        items.setProperty(at[1], "seconds", c.seconds);
        if (c.path === selected) { current = null; current = old; }
    }

    function dayKey(epoch) { const d = new Date(epoch * 1000); return d.getFullYear() * 10000 + (d.getMonth() + 1) * 100 + d.getDate(); }
    function dayLabel(epoch) {
        const d = new Date(epoch * 1000), now = new Date();
        const start = x => new Date(x.getFullYear(), x.getMonth(), x.getDate()).getTime();
        const ago = Math.round((start(now) - start(d)) / 86400000);
        if (ago === 0) return Words.tr("Today");
        if (ago === 1) return Words.tr("Yesterday");
        if (ago > 1 && ago < 7) return Qt.locale().dayName(d.getDay(), Locale.LongFormat);
        return Qt.formatDate(d, d.getFullYear() === now.getFullYear() ? "d MMMM" : "d MMMM yyyy");
    }

    function rebuild(list) {
        const map = {}, at = {};
        days.clear();
        let key = -1, group = null, d = -1;
        const groups = [];
        for (const c of list) {
            map[c.path] = c;
            const k = dayKey(c.epoch);
            if (k !== key) { key = k; group = { key: k, label: dayLabel(c.epoch), items: [] }; groups.push(group); d++; }
            at[c.path] = [d, group.items.length];
            group.items.push({ path: c.path, kind: c.kind, thumb: c.thumb, seconds: c.seconds });
        }
        for (const g of groups) days.append(g);
        captures = list; byPath = map; where = at;
    }

    function select(path) {
        selected = path;
        current = byPath[path] ?? null;
        asking = "";
    }
    function step(by) {
        if (!captures.length) return;
        let i = captures.findIndex(c => c.path === selected);
        i = i < 0 ? 0 : Math.max(0, Math.min(captures.length - 1, i + by));
        select(captures[i].path);
    }
    // Days start a new row, even when the last row of the previous day was short.
    function stepRow(direction) {
        const at = where[selected];
        if (!at) { step(0); return; }
        let day = at[0];
        const column = at[1] % columns;
        let row = Math.floor(at[1] / columns) + direction;
        if (row < 0) {
            if (day === 0) return;
            day--;
            row = Math.floor((days.get(day).items.count - 1) / columns);
        } else if (row * columns >= days.get(day).items.count) {
            if (day + 1 >= days.count) return;
            day++;
            row = 0;
        }
        const items = days.get(day).items;
        select(items.get(Math.min(row * columns + column, items.count - 1)).path);
    }

    // --- Words for a capture ---

    function kindWord(c) {
        if (!c) return "";
        const base = c.kind === "shot" ? Words.tr("Screenshot") : c.kind === "camera" ? Words.tr("Recording of you") : Words.tr("Screen recording");
        const n = name(c.path);
        const made = / marked\.[a-z]+$/i.test(n) ? Words.tr("marked up") : / \(blurred( \d+)?\)\./.test(n) ? Words.tr("blurred copy")
                   : / \(trimmed( \d+)?\)\./.test(n) ? Words.tr("trimmed") : / \(small( \d+)?\)\./.test(n) ? Words.tr("smaller copy") : "";
        return made ? Words.tr("{kind}, {how}", { kind: base, how: made }) : base;
    }
    function name(path) { return String(path).split("/").pop(); }
    function isPicture(c) { return !!c && c.kind === "shot"; }
    // On Files' and Peek's one scale (FilesModel.size): powers of 1024, "14 KB", "3.2 MB".
    function bytesWord(b) {
        if (b < 1024) return Words.n(b, "{n} byte", "{n} bytes");
        const units = ["KB", "MB", "GB", "TB", "PB"];
        let v = b, i = -1;
        while (v >= 1024 && i < units.length - 1) { v /= 1024; i++; }
        return (v < 10 ? v.toFixed(1) : String(Math.round(v))) + " " + units[i];
    }
    function clock(s) {
        const t = Math.round(s), h = Math.floor(t / 3600), m = Math.floor((t % 3600) / 60), x = t % 60;
        const two = n => (n < 10 ? "0" : "") + n;
        return h > 0 ? h + ":" + two(m) + ":" + two(x) : m + ":" + two(x);
    }
    function facts(c) {
        if (!c) return "";
        const when = Words.tr("{day} at {time}", { day: dayLabel(c.epoch), time: Style.formatTime(new Date(c.epoch * 1000)) });
        const parts = [when];
        if (c.seconds >= 0) parts.push(clock(c.seconds));
        if (c.w > 0) parts.push(c.w + " × " + c.h);
        parts.push(bytesWord(c.bytes));
        return parts.join("  ·  ");
    }

    // --- Doing ---

    property string asking: ""          // a verb waiting for a second yes (delete)
    property var trashed: null          // the capture last moved to the Trash: { name (in the Trash), path }, for Ctrl+Z

    // Ctrl+Z: the capture last moved to the Trash comes back where it was, and is selected again.
    function putBack() {
        const t = trashed;
        if (!t) { say(Words.tr("Nothing to put back")); return; }
        run(Words.tr("Putting it back…"), ["takumi", "files", "restore", t.name], (code, out, err) => {
            if (code !== 0) { say(told(code, out, err, Words.tr("It could not be put back")), true); return; }
            trashed = null;
            let to = t.path;
            try { to = JSON.parse(out.filter(l => l.startsWith("{")).pop()).to || to; } catch (e) {}
            wanted = to;
            say(Words.tr("Put back {name}", { name: name(to) }));
            refresh();
        });
    }

    Process {
        id: worker
        property var lines: []
        property var errs: []
        property var then: null
        stdout: SplitParser { onRead: line => worker.lines.push(line) }
        stderr: SplitParser { onRead: line => worker.errs.push(line) }
        onExited: (code, status) => {
            const t = worker.then;
            worker.then = null;
            lib.busy = "";
            if (t) t(code, worker.lines, worker.errs);
        }
    }
    // run <what it is doing, said meanwhile> <argv> <then(code, out, err)>: one at a time.
    function run(doing, argv, then) {
        if (worker.running) { const doing = busy.replace(/…$/, ""); say(Words.tr("One thing at a time: {doing} first", { doing: Words.code === "" ? doing.toLowerCase() : doing })); return false; }
        worker.lines = []; worker.errs = []; worker.then = then;
        busy = doing; said = doing; saidBad = false; saidTimer.stop();
        worker.command = ["env", "TAKUMI_STUDIO=1"].concat(argv);
        worker.running = true;
        return true;
    }
    // The last thing a command said: its output, or what went wrong.
    function told(code, out, err, fallback) {
        const o = out.filter(l => l.trim()), e = err.filter(l => l.trim());
        if (code === 0) return o.length ? o[o.length - 1] : fallback;
        return e.length ? e[e.length - 1] : o.length ? o[o.length - 1] : fallback;
    }
    function detached(argv) { Quickshell.execDetached(["env", "TAKUMI_STUDIO=1"].concat(argv)); }

    function act(verb) {
        const c = current;
        if (!c) return;
        const p = c.path, n = name(p);
        switch (verb) {
        case "open":
            Quickshell.execDetached(["xdg-open", p]);
            say(isPicture(c) ? Words.tr("Opened in Image Viewer") : Words.tr("Playing in the video player"));
            break;
        case "markup":
            watchNew = true;
            detached(["takumi", "screen", "markup", p]);
            say(Words.tr("Mark up opened. Enter keeps a marked-up copy beside this one, and copies it"));
            break;
        case "copy":
            run(Words.tr("Copying…"), ["takumi", "studio", "copy", p], (code, out, err) => say(told(code, out, err, Words.tr("Copied")), code !== 0));
            break;
        case "text":
            run(Words.tr("Reading the words…"), ["takumi", "studio", "text", p], (code, out, err) => {
                if (code === 0) {
                    const first = out.join(" ").replace(/\s+/g, " ").trim();
                    say(Words.tr("Copied the text: “{text}”", { text: first.length > 48 ? first.slice(0, 48) + "…" : first }));
                } else say(told(code, out, err, Words.tr("No words found")), code !== 3);
            });
            break;
        case "trim":
            run(Words.tr("Opening the Core…"), ["takumi", "studio", "trim", p], (code, out, err) => {
                if (code === 0) { watchNew = true; say(Words.tr("The Core asks which part to keep. Press Enter there")); }
                else say(told(code, out, err, Words.tr("The Core is not running")), true);
            });
            break;
        case "smaller":
            watchNew = true;
            detached(["takumi", "share", "shrink", p]);
            say(Words.tr("Making a smaller copy beside it. The Core says when it is ready"));
            break;
        case "share":
            detached(["takumi", "share", p]);
            say(Words.tr("LocalSend opens with {name}: choose who gets it", { name: n }));
            break;
        case "show":
            run(Words.tr("Opening Files…"), ["takumi", "studio", "show", p], (code, out, err) => say(told(code, out, err, Words.tr("Files shows it")), code !== 0));
            break;
        case "delete":
            asking = "";
            run(Words.tr("Moving to the Trash…"), ["takumi", "studio", "delete", p], (code, out, err) => {
                let into = "";
                try { into = JSON.parse(out.filter(l => l.startsWith("{")).pop() || "{}").trashed || ""; } catch (e) {}
                trashed = code === 0 && into ? { name: into, path: p } : null;
                if (trashed) say(Words.tr("Moved {name} to the Trash. Ctrl+Z puts it back", { name: n }));
                else say(told(code, out.filter(l => !l.startsWith("{")), err, Words.tr("Moved to the Trash")), code !== 0);
                if (code === 0) {
                    const i = captures.findIndex(x => x.path === p);
                    const next = captures[i + 1] ?? captures[i - 1];
                    wanted = next ? next.path : "";
                    refresh();
                }
            });
            break;
        }
    }

    // --- Taking something new: the window steps aside, then comes back on what was taken ---

    property bool away: false
    property string awayFor: ""        // area, window, screen, text, record, camera
    property bool sawRecording: false
    // A count before a screenshot (takumi screen shot --in): time to open a menu or bring a window up.
    property bool counting: false
    function take(what) {
        if (away || worker.running) return;
        awayFor = what; sawRecording = false; away = true;
        stepAside.restart();
        backAnyway.interval = Sizes.awayFor;
        backAnyway.restart();
    }
    function comeBack() { away = false; awayFor = ""; backAnyway.stop(); refresh(); }
    // The window is gone from the screen before niri takes the picture.
    Timer {
        id: stepAside
        interval: 350
        onTriggered: {
            const w = lib.awayFor;
            if (w === "area" || w === "window" || w === "screen") {
                lib.run(Words.tr("Taking a screenshot…"), ["takumi", "screen", "shot", w, "--wait"].concat(lib.counting ? ["--in", String(Sizes.countIn)] : []), (code, out, err) => {
                    const got = out.filter(l => l.startsWith("/")).pop();
                    if (code === 0 && got) { lib.wanted = got; lib.say(Words.tr("Taken, and copied")); }
                    else if (code !== 3) lib.say(lib.told(code, out, err, Words.tr("Takumi could not take the screenshot")), true);
                    lib.comeBack();
                });
            } else if (w === "text") {
                lib.run(Words.tr("Reading the screen…"), ["takumi", "screen", "text"], (code, out, err) => {
                    const words = out.join(" ").replace(/\s+/g, " ").trim();
                    if (code === 0 && words) lib.say(Words.tr("Copied the text: “{text}”", { text: words.length > 48 ? words.slice(0, 48) + "…" : words }));
                    else if (code !== 0) lib.say(lib.told(code, out, err, Words.tr("Copying text needs tesseract")), true);
                    lib.comeBack();
                });
            } else if (w === "record") {
                lib.watchNew = true;
                lib.detached(["takumi", "screen", "record"]);
            } else if (w === "camera") {
                lib.watchNew = true;
                lib.detached(["takumi", "video", "camera"]);
            }
        }
    }
    // A recording keeps the window away until it is saved; one that never starts (Esc, no camera) gives it back.
    onRecordingChanged: {
        if (!away || (awayFor !== "record" && awayFor !== "camera")) return;
        if (recording) { sawRecording = true; backAnyway.stop(); }
        else if (sawRecording) comeBack();
    }
    Timer {
        id: backAnyway
        onTriggered: if (lib.away && !(lib.sawRecording && lib.recording)) lib.comeBack()
    }

    Timer {
        interval: lib.away ? Sizes.pollAway : Sizes.poll
        running: true; repeat: true; triggeredOnStart: true
        onTriggered: lib.refresh()
    }

    // takumi studio open <file>: select it; the window was brought to the front by niri.
    FileView {
        path: (Quickshell.env("XDG_RUNTIME_DIR") || (Quickshell.env("HOME") + "/.local/state/takumi")) + "/takumi-studio.select"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: { const p = text().trim(); if (p) { lib.wanted = p; lib.refresh(); } }
    }
}
