// What Files knows, and every way it changes anything: the folder it is in (`takumi files watch`, said again
// whenever the folder changes), the places down its side (`takumi files places`), what Space shows (`takumi
// files peek`), and the acts: open, rename, new folder, the Trash and back, copy, move and paste, each a
// `takumi files` command. It runs nothing but takumi. Every act that changes where things are is remembered,
// newest last, so Ctrl+Z takes it back. See docs/files.md.
import QtQuick
import Quickshell
import Quickshell.Io
import "../Look"
import "../Shared/DropFiles.js" as DropFiles

Item {
    id: store
    signal choosePhoto()
    visible: false

    // --- Where it is ---
    property string folder: ""
    property string name: ""
    property string parentFolder: ""
    property bool writable: true
    property var disk: null              // { size, free, mount } in bytes: the disk this folder is on
    property var items: []               // as takumi files list says them
    property var trashed: ({})           // in the Trash: name -> { from, trashed } (takumi files trashed)
    property bool loaded: false
    property string problem: ""          // why the folder cannot be shown, in words
    property var back: []
    property var forth: []
    property string pendingSelect: ""    // a name to choose once the folder has been read

    property var pendingReveal: null
    signal revealed()

    // --- How it is shown ---
    property string lens: "list"         // list or grid: one body, two lenses, the same choice in both
    property string order: "name"        // name, changed or size
    property bool showHidden: false
    onShowHiddenChanged: if (seeking && seekSaid !== "") seekNow()
    readonly property var view: {
        const out = items.filter(i => showHidden || !i.hidden);
        const byName = (a, b) => store.nameOrder(a.name, b.name);
        if (order === "changed") out.sort((a, b) => b.modified - a.modified || byName(a, b));
        else if (order === "size") {
            // A folder's displayed size is its item count. An unreadable folder follows empty ones.
            const amount = i => i.kind === "folder" ? (i.count ?? -1) : i.size;
            out.sort((a, b) => (b.kind === "folder") - (a.kind === "folder") || amount(b) - amount(a) || byName(a, b));
        }
        else out.sort((a, b) => (b.kind === "folder") - (a.kind === "folder") || byName(a, b));
        return out;
    }
    // Names in the order people read them, whatever the session's locale: case aside, and runs of digits as
    // numbers ("note 2" before "note 10"); a tie falls back to the names as they are.
    function nameOrder(a, b) {
        const x = a.toLowerCase().match(/\d+|\D+/g) || [], y = b.toLowerCase().match(/\d+|\D+/g) || [];
        for (let i = 0; i < Math.min(x.length, y.length); i++) {
            if (x[i] === y[i]) continue;
            const dx = /^\d/.test(x[i]), dy = /^\d/.test(y[i]);
            if (dx && dy) return (parseInt(x[i], 10) - parseInt(y[i], 10)) || (x[i].length - y[i].length);
            return x[i] < y[i] ? -1 : 1;
        }
        return (x.length - y.length) || (a < b ? -1 : a > b ? 1 : 0);
    }
    // Rows move when the sort changes or the watcher sends a new listing.
    // Resolve the cursor and Shift anchor by filename before another action can use them.
    property string cursorName: ""
    property int cursorAt: -1            // where the cursor last was, for when what is under it goes
    onCurrentChanged: if (current >= 0) cursorAt = current
    property string anchorName: ""
    property var chosen: Object.create(null)
    readonly property var positions: {
        const indices = Object.create(null);
        for (let i = 0; i < view.length; ++i) indices[view[i].name] = i;
        return indices;
    }
    readonly property int current: positions[cursorName] ?? -1
    readonly property int anchor: positions[anchorName] ?? -1
    onPositionsChanged: reconcile()
    readonly property var chosenItems: view.filter(i => chosen[i.name] === true)
    readonly property int chosenCount: chosenItems.length
    readonly property var currentItem: current >= 0 && current < view.length ? view[current] : null

    // --- Readings for the sentence and the scales ---
    property int clock: Math.floor(Date.now() / 1000)
    readonly property int hiddenCount: items.filter(i => i.hidden).length
    readonly property int folderCount: view.filter(i => i.kind === "folder").length
    // The languages here by bytes, as GitHub's Linguist counts a repository: programming and markup only, data
    // and prose left out. [{ lang, tint, bytes, share }], largest first.
    readonly property var langs: {
        const by = {}; let all = 0;
        for (const i of view) {
            if (!i.lang || (i.code !== "p" && i.code !== "m") || i.size <= 0) continue;
            if (!by[i.lang]) by[i.lang] = { lang: i.lang, tint: i.tint, bytes: 0 };
            by[i.lang].bytes += i.size; all += i.size;
        }
        return Object.values(by).sort((a, b) => b.bytes - a.bytes).map(l => Object.assign(l, { share: l.bytes / all }));
    }
    readonly property real fileBytes: view.reduce((s, i) => s + (i.kind === "folder" ? 0 : i.size), 0)
    readonly property int today: {
        const d = new Date(clock * 1000); d.setHours(0, 0, 0, 0);
        const start = d.getTime() / 1000;
        return view.filter(i => i.modified >= start).length;
    }
    readonly property bool inTrash: !!places?.trash && folder === places.trash.path

    // --- The side ---
    property var places: null            // { places, trash, drives, disk }

    // --- Space ---
    property bool peeking: false
    property var peekData: null          // what takumi files peek said of the current item

    // --- Renaming, finding, the path typed ---
    property string renaming: ""         // the name being renamed in place
    property string renameDraft: ""      // what has been typed for it so far
    property bool renameHeld: false
    // A folder read again while a name is typed waits until it is done: its rows are made again, and the letters go astray.
    property var heldBack: null
    onRenamingChanged: { renameDraft = ""; if (renaming === "" && heldBack) { const j = heldBack; heldBack = null; if (j.folder === folder) heard(j); } }
    function renameLost() { renameCheck.restart(); }
    Timer { id: renameCheck; interval: Sizes.renameGrace; onTriggered: if (!store.renameHeld) store.renaming = "" }
    property string finding: ""          // letters typed to find a name
    property bool typingPath: false

    // --- Cut (Ctrl+X): moved by the next paste, in another folder ---
    property var cut: []                 // the paths cut
    property string cutFrom: ""          // the folder they are in
    readonly property var cutHere: {     // name → true: what is cut, faint in this folder
        const o = {};
        if (cutFrom === folder) for (const p of cut) o[p.replace(/^.*\//, "")] = true;
        return o;
    }

    // --- Finding below this folder (Ctrl+F): takumi files find, read as it finds ---
    property bool seeking: false
    property string seekWords: ""
    // The words as they are looked for: any space between them (a Japanese input's ideographic space too) is one.
    readonly property string seekSaid: seekWords.replace(/\s+/g, " ").trim()
    property bool seekBusy: false
    property bool seekPending: false
    property bool seekMore: false        // it stopped at Sizes.seekMost; there are more
    property int foundAt: -1             // the one found the keys are on
    ListModel { id: foundList }          // each { line: its JSON }, as takumi files find said it
    property alias found: foundList

    // --- What is going, and what was done ---
    property var job: null               // { verb, into, done, total, name, items }
    // Feedback belongs to the folder in which it appeared. Undo has its own lifetime.
    onFolderChanged: last = null
    onLastChanged: if (last) feedback.restart()
    Timer { id: feedback; interval: 12000; onTriggered: store.last = null }
    property var last: null              // { words, when, undo: bool }
    property var undos: []               // newest last: { what, … }
    property bool draggingOut: false     // a drag that started here: let go on a folder here, it is a move

    // ------------------------------------------------------------------------------------------------
    function placeGlyph(kind) {
        return ({ home: "home", desktop: "display", documents: "doc", downloads: "down", pictures: "picture", music: "headphones", videos: "video" })[kind] ?? "";
    }
    function home() { return Quickshell.env("HOME"); }
    function join(dir, n) { return dir === "/" ? "/" + n : dir + "/" + n; }
    function pathOf(item) { return join(folder, item.name); }
    // The way back is promised only with the act that has just been added to it, never beside a later message.
    property int undosTold: 0
    function words(w) { last = { words: w, when: clock, undo: undos.length > undosTold }; undosTold = undos.length; }
    // A row for a screen reader: its name, what it is, its size and when it changed.
    function spoken(i) { return [i.name, i.kind === "folder" ? Words.tr("folder") + " · " + count(i) : i.kind === "link" ? "" : size(i.size), when(i.modified)].filter(s => s !== "").join(", "); }

    function size(b) { return Words.size(b); }
    // Where a size sits on the one size scale, 0 to 1.
    function sizeAt(b) { return b <= 1 ? 0 : Math.max(0, Math.min(1, Math.log(b) / Math.log(1024) / Sizes.sizeSpan)); }
    // Where an age sits on the age scale, 0 (now) to 1 (five years or more).
    function ageAt(t) {
        const s = Math.max(Sizes.ageFrom, clock - t);
        return Math.max(0, Math.min(1, Math.log(s / Sizes.ageFrom) / Math.log(Sizes.ageTo / Sizes.ageFrom)));
    }
    // When, as a reading: "now", "12 min ago", "14:02", "Yesterday 14:02", "Mon 14:02", "12 Mar", "12 Mar 2024".
    function when(t) {
        const s = clock - t;
        if (s < 60) return Words.tr("now");
        if (s < 3600) return Words.tr("{n} min ago", { n: Math.floor(s / 60) });
        const d = new Date(t * 1000), now = new Date(clock * 1000);
        const midnight = new Date(now); midnight.setHours(0, 0, 0, 0);
        const hm = Style.formatTime(d);
        if (d >= midnight) return hm;
        if (d >= midnight - 86400000) return Words.tr("Yesterday {time}", { time: hm });
        if (d >= midnight - 6 * 86400000) return Words.date(d, "ddd") + " " + hm;
        if (d.getFullYear() === now.getFullYear()) return Words.date(d, "d MMM");
        return Words.date(d, "d MMM yyyy");
    }
    // In the Trash, where a thing came from and when it went: "from ~/work/b · trashed 09:23".
    function trashedFrom(item) {
        const t = inTrash && item ? trashed[item.name] : null;
        if (!t || !t.from) return "";
        if (!t.trashed) return Words.tr("from {place}", { place: said(t.from) });
        const d = new Date(t.trashed * 1000), midnight = new Date(clock * 1000); midnight.setHours(0, 0, 0, 0);
        return Words.tr("from {place} · trashed {time}", { place: said(t.from), time: d >= midnight ? Style.formatTime(d) : when(t.trashed) });
    }
    onItemsChanged: {
        if (!inTrash) trashed = ({});
        else if (!trashReader.running) trashReader.running = true;
    }
    Process {
        id: trashReader
        command: ["takumi", "files", "trashed"]
        stdout: StdioCollector { onStreamFinished: { try { store.trashed = JSON.parse(text); } catch (e) { store.trashed = ({}); } } }
    }
    function exactly(t) { const d = new Date(t * 1000); return Words.date(d, "d MMMM yyyy") + ", " + Style.formatTime(d, true); }
    function kindWords(k, lang) {
        if (lang) return k === "code" ? Words.tr("{lang} code", { lang: lang }) : lang;
        switch (k) {
        case "folder": return Words.tr("Folder");
        case "picture": return Words.tr("Picture");
        case "video": return Words.tr("Video");
        case "audio": return Words.tr("Sound");
        case "pdf": return Words.tr("PDF");
        case "text": return Words.tr("Text");
        case "code": return Words.tr("Code");
        case "document": return Words.tr("Document");
        case "sheet": return Words.tr("Spreadsheet");
        case "slides": return Words.tr("Slides");
        case "archive": return Words.tr("Archive");
        case "app": return Words.tr("App");
        case "program": return Words.tr("Program");
        case "link": return Words.tr("Link to nothing");
        default: return Words.tr("File");
        }
    }
    function count(i) {
        if (i.count === null || i.count === undefined) return Words.tr("cannot be read");
        return Words.n(i.count, "{n} item", "{n} items");
    }
    function url(path) { return "file://" + path.split("/").map(encodeURIComponent).join("/"); }
    // The path as people say it: ~ for home.
    function said(path) { const h = home(); return path === h ? "~" : path.startsWith(h + "/") ? "~" + path.slice(h.length) : path; }
    function placeName(path) {
        if (path === home()) return Words.tr("Home");
        if (inTrash) return Words.tr("Trash");
        return path.replace(/^.*\//, "") || "/";
    }

    // --- Going places -----------------------------------------------------------------------------------
    function location() { return { path: folder, selected: cursorName }; }
    function go(path, select) {
        if (!path) return;
        if (path.startsWith("~")) path = home() + path.slice(1);
        if (path.length > 1) path = path.replace(/\/+$/, "");
        if (folder !== "" && path !== folder) { back = back.concat([location()]); forth = []; }
        open(path, select ?? "");
    }
    // A browser may have just finished renaming a partial download. Re-read
    // even the current folder if the last watcher snapshot predates the file.
    function reveal(path, names, details) {
        if (seeking) endSeek();
        typingPath = false;
        finding = "";
        renaming = "";
        withFor = "";
        peeking = false;
        if (names.some(n => n.startsWith("."))) showHidden = true;
        if (folder !== path) go(path, "");
        else if (!loaded || names.some(n => positions[n] === undefined)) open(path, "", true);
        pendingSelect = "";
        pendingReveal = { names, details };
        if (loaded) finishReveal();
    }
    function finishReveal() {
        const request = pendingReveal;
        pendingReveal = null;
        clearSelection();
        if (items.some(i => i.hidden && request.names.includes(i.name))) showHidden = true;
        const visibleNames = request.names.filter(n => positions[n] !== undefined);
        if (visibleNames.length) {
            pick(visibleNames[0]);
            const selected = Object.create(null);
            for (const n of visibleNames) selected[n] = true;
            chosen = selected;
            if (request.details) togglePeek();
        }
        revealed();
    }
    function open(path, select, force) {
        pendingReveal = null;
        if (!force && path === folder && loaded) { if (select) pick(select); return; }
        pendingSelect = select;
        if (folder !== path) { clearSelection(); items = []; renaming = ""; finding = ""; if (seeking) endSeek(); }
        folder = path; loaded = false; problem = ""; peeking = false; withFor = "";
        watcher.running = false;
        watcher.command = ["takumi", "files", "watch", path];
        watcher.running = true;
    }
    function goBack() { if (!back.length) return; forth = forth.concat([location()]); const p = back[back.length - 1]; back = back.slice(0, -1); open(p.path, p.selected); }
    function goForth() { if (!forth.length) return; back = back.concat([location()]); const p = forth[forth.length - 1]; forth = forth.slice(0, -1); open(p.path, p.selected); }
    function up() { if (parentFolder !== "") go(parentFolder, name); }

    function heard(j) {
        if (j.event === "gone") { problem = Words.tr("This folder has gone."); if (parentFolder !== "") open(parentFolder, ""); return; }
        if (j.event === "refused") { items = []; loaded = false; writable = false; problem = Words.tr("This folder cannot be read: it belongs to someone else."); return; }
        if (!Array.isArray(j.items)) return;
        if (renaming !== "" && j.folder === folder && positions[renaming] !== undefined && j.items.some(i => i.name === renaming)) { heldBack = j; return; }
        folder = j.folder; name = j.name; parentFolder = j.parent; writable = j.writable; disk = j.disk;
        items = j.items; loaded = true; problem = "";
        if (pendingReveal) { finishReveal(); return; }
        if (pendingSelect !== "") { pick(pendingSelect); pendingSelect = ""; }
        if (peeking) peekNow();
    }
    Process {
        id: watcher
        stdout: SplitParser {
            onRead: line => {
                let j = null;
                try { j = JSON.parse(line); } catch (e) { return; }
                store.heard(j);
            }
        }
        stderr: SplitParser { onRead: line => { if (line.trim() !== "") store.problem = line.trim(); } }
    }

    // --- Choosing --------------------------------------------------------------------------------------
    function clearSelection() {
        chosen = Object.create(null);
        cursorName = ""; anchorName = ""; peeking = false;
    }
    function reconcile() {
        if (!chosen) return;
        const left = Object.create(null);
        for (const n of Object.keys(chosen)) if (positions[n] !== undefined) left[n] = true;
        chosen = left;
        if (positions[cursorName] === undefined) {
            // Peeking, and what was shown has gone: the one that now stands in its place, so a set is gone through one by one.
            cursorName = Object.keys(left)[0] ?? "";
            if (!cursorName && peeking && cursorAt >= 0 && view.length) { cursorName = view[Math.min(cursorAt, view.length - 1)].name; chosen[cursorName] = true; }
            if (!cursorName) peeking = false;
            else if (peeking) peekNow();
        }
        if (positions[anchorName] === undefined) anchorName = cursorName;
    }
    function pick(n) {
        if (positions[n] !== undefined) moveTo(positions[n], false);
    }
    function moveTo(at, extend) {
        if (!view.length) return;
        at = Math.max(0, Math.min(view.length - 1, at));
        const c = Object.create(null);
        if (extend) {
            const start = anchor < 0 ? (current < 0 ? at : current) : anchor;
            anchorName = view[start].name;
            for (let k = Math.min(start, at); k <= Math.max(start, at); k++) c[view[k].name] = true;
        } else { anchorName = view[at].name; c[anchorName] = true; }
        cursorName = view[at].name; chosen = c;
        if (peeking) peekNow();
    }
    function toggle(at) {
        if (at < 0 || at >= view.length) return;
        const c = Object.assign(Object.create(null), chosen), n = view[at].name;
        if (c[n]) delete c[n]; else c[n] = true;
        chosen = c;
        cursorName = c[n] ? n : (Object.keys(c)[0] ?? "");
        anchorName = cursorName;
        if (!cursorName) peeking = false;
        else if (peeking) peekNow();
    }
    function chooseAll() {
        const c = Object.create(null);
        for (const i of view) c[i.name] = true;
        chosen = c;
        if (!cursorName && view.length) { cursorName = view[0].name; anchorName = cursorName; }
    }
    function targets() { return chosenItems; }
    function targetPaths() { return targets().map(i => pathOf(i)); }

    // Letters typed find the first name that starts with them; a pause starts a new word.
    function find(ch) {
        finding += ch;
        findTimer.restart();
        const f = finding.toLowerCase();
        let at = view.findIndex(i => i.name.toLowerCase().startsWith(f));
        if (at < 0) at = view.findIndex(i => i.name.toLowerCase().includes(f));
        if (at >= 0) moveTo(at, false);
    }
    Timer { id: findTimer; interval: Sizes.findHold; onTriggered: store.finding = "" }

    // --- Acts --------------------------------------------------------------------------------------------
    function activate(item) {
        if (!item) return;
        if (item.kind === "folder") { go(pathOf(item), ""); return; }
        if (inTrash) { words(Words.tr("Put it back first to open it")); return; }
        openAll([pathOf(item)]);
    }
    // One that is not opened says why: a program behind a picture's name (docs/files.md).
    function openAll(paths) { run(["takumi", "files", "open"].concat(paths), (lines, code, err) => { if (code !== 0) words(err); }); }
    function openChosen() {
        const t = targets();
        if (t.length === 1) { activate(t[0]); return; }
        const files = t.filter(i => i.kind !== "folder").map(i => pathOf(i));
        if (files.length && !inTrash) openAll(files);
    }
    function trash() {
        const p = targetPaths();
        if (!p.length || inTrash) return;
        run(["takumi", "files", "trash", "--json"].concat(p), (lines, code, err) => {
            const gone = lines.filter(l => l.trashed !== undefined);
            const back = gone.filter(l => l.trashed !== null).map(l => l.trashed);
            if (back.length) undos = undos.concat([{ what: "trash", names: back }]);
            if (gone.length) words(gone.length === 1 ? Words.tr("{name} is in the Trash", { name: gone[0].from.replace(/^.*\//, "") })
                                                     : Words.n(gone.length, "{n} item is in the Trash", "{n} items are in the Trash"));
            if (code !== 0) words(err || Words.tr("Some could not be moved to the Trash"));
            readPlaces();
        });
    }
    function restore() {
        if (!inTrash) return;
        const names = targets().map(i => i.name);
        if (!names.length) return;
        // Each comes back on its own; the sentence counts the ones that did and says why one did not.
        let left = names.length, back = 0, why = "";
        for (const n of names) run(["takumi", "files", "restore", "--json", n], (lines, code, err) => {
            if (code === 0) back++; else why = why || err || Words.tr("{name} could not be put back", { name: n });
            if (--left > 0) return;
            const done = back ? Words.n(back, "{n} item is back where it was", "{n} items are back where they were") : "";
            words(why ? (done ? done + " · " + why : why) : done);
            readPlaces();
        });
    }
    function startRename() { if (currentItem && !inTrash && writable) { renaming = currentItem.name; } }
    function rename(from, to) {
        renaming = "";
        if (to === "" || to === from) return;
        pendingSelect = to;
        run(["takumi", "files", "rename", "--json", join(folder, from), to], (lines, code, err) => {
            if (code !== 0) { words(err); pendingSelect = ""; return; }
            undos = undos.concat([{ what: "rename", from: lines[0].from, to: lines[0].to }]);
            words(Words.tr("{from} is now {to}", { from: from, to: to }));
        });
    }
    function newFolder() {
        if (!writable || inTrash) return;
        run(["takumi", "files", "folder", folder, Words.tr("New folder")], (lines, code, err) => {
            if (code !== 0 || !lines.length) { words(err); return; }
            const n = lines[0].path.replace(/^.*\//, "");
            undos = undos.concat([{ what: "folder", path: lines[0].path }]);
            pendingSelect = n;
            renaming = n;
        });
    }
    // Archives: what one holds taken out beside it; what is chosen put in one zip. Both can be taken back.
    function unpack() {
        const a = targets().filter(i => i.kind === "archive");
        if (!a.length || !writable) return;
        run(["takumi", "files", "unpack"].concat(a.map(i => pathOf(i))), (lines, code, err) => {
            if (!lines.length) { words(err || Words.tr("Nothing could be taken out")); return; }
            undos = undos.concat(lines.map(l => ({ what: "folder", path: l.into })));
            pendingSelect = lines[lines.length - 1].into.replace(/^.*\//, "");
            words(lines.length === 1 ? Words.tr("Taken out of {name}", { name: lines[0].from.replace(/^.*\//, "") }) : Words.n(lines.length, "{n} archive taken out", "{n} archives taken out"));
            if (code !== 0 && err) words(err);
        });
    }
    // A program someone ships as a tarball or an AppImage, made one of your apps (takumi app add): the download stays.
    function addApp(item) {
        if (!item) return;
        words(Words.tr("Adding {name} to your apps…", { name: item.name }));
        run(["takumi", "app", "add", "--json", pathOf(item)], (lines, code, err) => {
            if (code !== 0 || !lines.length) { words(err || Words.tr("{name} could not be added to your apps", { name: item.name })); return; }
            const a = lines[lines.length - 1];
            words(a.again ? Words.tr("Updated {name}: type {name} in the Core", { name: a.name }) : Words.tr("Added {name}: type {name} in the Core", { name: a.name }));
        });
    }
    // Where a program comes in a download: a tarball or an AppImage.
    function mayBeApp(item) { return !!item && item.kind !== "folder" && /\.(tar\.(gz|xz|zst|bz2)|tgz|txz|appimage)$/i.test(item.name); }
    function zip() {
        const t = targets();
        if (!t.length || !writable || inTrash) return;
        run(["takumi", "files", "zip"].concat(t.map(i => pathOf(i))), (lines, code, err) => {
            if (code !== 0 || !lines.length) { words(err); return; }
            undos = undos.concat([{ what: "folder", path: lines[0].made }]);
            pendingSelect = lines[0].made.replace(/^.*\//, "");
            words(Words.tr("{name} is made", { name: pendingSelect }));
        });
    }
    // Open with: the apps that say they open the file under the keys, the one it opens in now first.
    // Read when the menu opens on one file, so the list is there by the time Open with is chosen.
    property var withApps: []
    property bool withReading: false
    property string withFor: ""
    function readWith(item) {
        const p = pathOf(item);
        if (p === withFor) return;
        withFor = p; withApps = []; withReading = true;
        run(["takumi", "files", "with", p], (lines, code, err) => { if (withFor === p) { withApps = lines; withReading = false; } });
    }
    function openWith(id) {
        const p = targetPaths();
        if (p.length) Quickshell.execDetached(["takumi", "files", "open", "--with", id].concat(p));
    }
    // The one act that cannot be taken back: the window asks for it held (FilesPage), the command for --yes.
    function emptyTrash() {
        run(["takumi", "files", "empty", "--json", "--yes"], (lines, code, err) => {
            readPlaces();
            if (code !== 0 || !lines.length) { words(err || Words.tr("The Trash could not be emptied")); return; }
            words(Words.n(lines[0].emptied, "The Trash is empty: {n} thing gone for good", "The Trash is empty: {n} things gone for good")
                  + (lines[0].bytes > 0 ? " · " + size(lines[0].bytes) : ""));
        });
    }
    function clip() {
        const p = targetPaths();
        if (!p.length) return;
        uncut();
        Quickshell.execDetached(["takumi", "files", "clip"].concat(p));
        words(p.length === 1 ? Words.tr("{name} is copied: paste it in a folder or an app", { name: p[0].replace(/^.*\//, "") })
                             : Words.n(p.length, "{n} item is copied", "{n} items are copied"));
    }
    // Cut: nothing moves yet. What is cut goes on the clipboard as cut (takumi files clip --cut) and is faint here;
    // the next paste in another folder moves it there (takumi files paste), through the same move as a drag (never
    // over another, to another disk copied whole first), so Ctrl+Z takes it back. Anything copied since, here or
    // in another app, wins: the window asks now and then (takumi files clip --held) and lets the cut go once the
    // clipboard holds something else. The cut is let go once the paste is done, not before.
    function cutChosen() {
        const p = targetPaths();
        if (!p.length || inTrash) return;
        if (!writable) { words(Words.tr("This folder is not yours to change: what is here can be copied, not cut")); return; }
        const from = folder;
        run(["takumi", "files", "clip", "--cut"].concat(p), (lines, code, err) => {
            if (code !== 0) { words(err || Words.tr("It could not be cut")); return; }
            cut = p; cutFrom = from;
            words(p.length === 1 ? Words.tr("{name} is cut: paste it in another folder to move it there", { name: p[0].replace(/^.*\//, "") })
                                 : Words.n(p.length, "{n} item is cut: paste in another folder to move it there", "{n} items are cut: paste in another folder to move them there"));
        });
    }
    // Let the cut go: here, and for the next paste, which copies what is on the clipboard from now on.
    function uncut() { if (cut.length) { cut = []; cutFrom = ""; run(["takumi", "files", "clip", "--forget"], null); } }
    function cutCheck() {
        if (!cut.length) return;
        const was = cut;
        run(["takumi", "files", "clip", "--held"], (lines, code, err) => {
            if (cut !== was || code !== 0) return;
            if (!lines.length || !Array.isArray(lines[0]) || !lines[0].length) { cut = []; cutFrom = ""; }
        });
    }
    Timer { interval: Sizes.cutEvery; running: store.cut.length > 0; repeat: true; onTriggered: store.cutCheck() }
    readonly property bool cutIsHere: cut.length > 0 && cutFrom === folder
    function paste() {
        if (!writable || inTrash) return;
        if (cutIsHere) { words(Words.tr("What is cut is in this folder already: paste it in another")); return; }
        transfer(["takumi", "files", "paste", "--json", folder], "paste");
    }

    // Finding below this folder: words typed, looked for after a pause, the names found listed as they come. A
    // folder found opens in the window; a file in its app. Shown in its folder, it is chosen there.
    function startSeek() { if (inTrash || folder === "") return; peeking = false; finding = ""; seeking = true; }
    function endSeek() {
        seekTimer.stop(); seekPending = false;
        if (seeker.running) seeker.signal(15);
        foundList.clear(); foundAt = -1; seekWords = ""; seekBusy = false; seekMore = false; seeking = false;
    }
    function seek(w) {
        seekWords = w;
        // Enter and Shift+Enter must never act on the previous query.
        foundList.clear(); foundAt = -1; seekMore = false;
        seekPending = false;
        seekBusy = seekSaid !== "";
        seekTimer.restart();
        if (seeker.running) seeker.signal(15);
    }
    Timer { id: seekTimer; interval: Sizes.seekWait; onTriggered: store.seekNow() }
    function seekNow() {
        seekTimer.stop();
        foundList.clear(); foundAt = -1; seekMore = false;
        const w = seekSaid;
        seekBusy = seeking && w !== "";
        seekPending = seekBusy && seeker.running;
        if (seeker.running) { seeker.signal(15); return; }
        if (!seekBusy) return;
        // `--`: the words are words, even one that reads like an option.
        seeker.command = ["takumi", "files", "find", "--json", "--most", String(Sizes.seekMost)].concat(showHidden ? ["--hidden"] : []).concat(["--", folder, w]);
        seeker.running = true;
    }
    // A line from a search that is no longer the one asked (other words, another folder) is let go.
    function seekHeard(j) {
        if (!seeking || !seekBusy || seekTimer.running || seekPending) return;
        const w = seekSaid.toLowerCase().split(" ");
        if (j.event === "found") {
            const n = j.name.toLowerCase();
            if (!j.path.startsWith(folder === "/" ? "/" : folder + "/") || !w.every(x => n.includes(x))) return;
            foundList.append({ line: JSON.stringify(j) });
            if (foundAt < 0) foundAt = 0;
        } else if (j.event === "done" && j.folder === folder && j.words === seekSaid) {
            seekMore = j.more; seekBusy = false;
        }
    }
    function foundItem(i) { return i >= 0 && i < foundList.count ? JSON.parse(foundList.get(i).line) : null; }
    function openFound(i) {
        const j = foundItem(i);
        if (!j) return;
        if (j.kind === "folder") { endSeek(); go(j.path, ""); }
        else openAll([j.path]);
    }
    function revealFound(i) {
        const j = foundItem(i);
        if (!j) return;
        endSeek();
        go(j.path.replace(/\/[^\/]*$/, "") || "/", j.name);
    }
    function walkFound(by) { if (foundList.count) foundAt = Math.max(0, Math.min(foundList.count - 1, (foundAt < 0 ? 0 : foundAt) + by)); }
    Process {
        id: seeker
        stdout: SplitParser { onRead: line => { let j = null; try { j = JSON.parse(line); } catch (e) { return; } store.seekHeard(j); } }
        onExited: {
            if (store.seekPending) Qt.callLater(store.seekNow);
            else if (!seekTimer.running) store.seekBusy = false;
        }
    }
    function copyIn(paths, into) { transfer(["takumi", "files", "copy", "--json"].concat(paths).concat([into]), "copy"); }
    function moveIn(paths, into) { transfer(["takumi", "files", "move", "--json"].concat(paths).concat([into]), "move"); }
    // Files let go on the window or on a place: from this window they move, from anywhere else they are copied,
    // so nothing leaves where another app put it unless you say so. Let go on the Trash, it goes in the Trash.
    function letGo(d, into) {
        const paths = DropFiles.paths(d.urls);
        if (!paths.length || !into) return;
        d.accept();
        const fromHere = draggingOut;
        draggingOut = false;
        if (inTrash && into === folder) return;
        // Carried here in the Core (Core/CarrySeg.qml): arrived. The Core cannot tell by itself, since a drop on a Qt
        // window reports nothing back to where it came from.
        if (!fromHere) Quickshell.execDetached(["takumi", "files", "carry", "--off"].concat(paths));
        if (places && places.trash && into === places.trash.path) {
            run(["takumi", "files", "trash", "--json"].concat(paths), (lines, code, err) => {
                const back = lines.filter(l => l.trashed).map(l => l.trashed);
                if (back.length) undos = undos.concat([{ what: "trash", names: back }]);
                words(code === 0 ? Words.n(lines.length, "{n} item is in the Trash", "{n} items are in the Trash") : err);
                readPlaces();
            });
            return;
        }
        const left = paths.filter(p => p !== into && (p.replace(/\/[^\/]*$/, "") || "/") !== into);
        if (!left.length) return;
        if (fromHere) moveIn(left, into); else copyIn(left, into);
    }
    function offer() {
        const p = targets().filter(i => i.kind !== "folder").map(i => pathOf(i));
        if (p.length) Quickshell.execDetached(["takumi", "drop", "open"].concat(p));
    }
    // Hand what is chosen to another part of Takumi, the way GNOME Files' right-click scripts do (places.sends
    // says which are set up here): it runs on its own and says what happens in the Core.
    function hand(argv, items) {
        const p = items.map(i => pathOf(i));
        if (p.length) Quickshell.execDetached(argv.concat(p));
    }
    function keep(path, on) {
        run(["takumi", "files", "keep"].concat(on ? [] : ["--remove"]).concat([path]), (lines, code, err) => {
            if (code !== 0) words(err);
            else if (on) words(Words.tr("{name} is kept in the side", { name: placeName(path) }));
            else {
                // A right-click lets a kept folder go at once, so it is one Ctrl+Z from back.
                undos = undos.concat([{ what: "unkeep", path: path }]);
                words(Words.tr("{name} is no longer kept", { name: path.replace(/^.*\//, "") }));   // the stamp says Ctrl+Z
            }
            readPlaces();
        });
    }
    function drive(verb, d) {
        if (verb === "open" && d.state === "open" && d.mount) { go(d.mount, ""); return; }
        run(["takumi", "drive", verb, d.device], (lines, code, err) => {
            if (code !== 0) words(err || (verb === "eject" ? Words.tr("{name} could not be ejected", { name: d.name }) : Words.tr("{name} could not be opened", { name: d.name })));
            else if (verb === "eject") { words(Words.tr("{name} can be taken out", { name: d.name })); if (folder.startsWith(d.mount)) go(home(), ""); }
            readPlaces();
        });
    }
    // Earlier keeps the index locally. Only restoring needs the backup drive.
    readonly property string historyTarget: {
        const t = targets();
        if (seeking || inTrash || t.length !== 1 || ["folder", "link"].includes(t[0].kind)) return "";
        const p = pathOf(t[0]);
        return p.startsWith(home() + "/") ? p : "";
    }
    property bool showingHistory: false
    property bool readingHistory: false
    property bool restoringVersion: false
    property var versions: []
    property bool backupsOff: false    // takumi earlier versions said there are no backups at all (status 3)
    property int versionAt: 0
    property int historyRequest: 0
    onHistoryTargetChanged: closeHistory()
    function closeHistory() {
        historyRequest++;
        showingHistory = false;
        readingHistory = false;
        backupsOff = false;
        versions = [];
    }
    function showHistory() {
        const path = historyTarget;
        if (!path || restoringVersion) return;
        const request = ++historyRequest;
        versionAt = 0;
        showingHistory = true;
        readingHistory = true;
        run(["takumi", "earlier", "versions", path], (lines, code, err) => {
            if (request !== historyRequest) return;
            readingHistory = false;
            backupsOff = code === 3;
            if (code !== 0 && code !== 3) { closeHistory(); words(err); return; }
            versions = code === 0 ? lines : [];
        });
    }
    function restoreVersion() {
        const path = historyTarget, version = versions[versionAt], here = folder;
        if (!showingHistory || !path || !version || !writable || restoringVersion) return;
        restoringVersion = true;
        run(["takumi", "earlier", "restore", "--json", version.snapshot, path], (lines, code, err) => {
            restoringVersion = false;
            if (code !== 0 || !lines[0]?.saved) { words(err || Words.tr("That version could not be read")); return; }
            const copy = lines[0];
            undos = undos.concat([{ what: "copy", copies: [copy.saved] }]);
            if (path === historyTarget) closeHistory();
            if (folder === here) {
                if (view.some(i => i.name === copy.name)) pick(copy.name);
                else pendingSelect = copy.name;
            }
            words(folder === here ? copy.words : copy.saved);
        });
    }

    // Backups off: the Palette opens on setting them up, as Earlier's empty day does.
    function setUpBackups() { Quickshell.execDetached(["takumi", "earlier", "backups"]); }

    function undo() {
        if (!undos.length) { words(Words.tr("Nothing to take back")); return; }
        const u = undos[undos.length - 1];
        undos = undos.slice(0, -1);
        const done = (code, err) => { words(code === 0 ? Words.tr("Taken back") : (err || Words.tr("It could not be taken back"))); readPlaces(); };
        if (u.what === "trash") {
            run(["takumi", "files", "restore", "--json"].concat(u.names), (l, c, e) => done(c, e));
        } else if (u.what === "rename") {
            run(["takumi", "files", "rename", "--json", u.to, u.from.replace(/^.*\//, "")], (l, c, e) => done(c, e));
        } else if (u.what === "folder") {
            run(["takumi", "files", "trash", "--json", u.path], (l, c, e) => done(c, e));
        } else if (u.what === "move") {
            // Each goes back to the folder it came from, under the name it had there: one numbered on the way
            // ("photo 2.jpg") goes back as "photo.jpg", or numbered again if that name has been taken since.
            const by = {};
            for (const m of u.moves) {
                const d = m.from.replace(/\/[^\/]*$/, "") || "/", was = m.from.replace(/^.*\//, "");
                if (m.to.replace(/^.*\//, "") !== was) transfer(["takumi", "files", "move", "--json", "--as", was, m.to, d], "back");
                else (by[d] = by[d] || []).push(m.to);
            }
            for (const d in by) transfer(["takumi", "files", "move", "--json"].concat(by[d]).concat([d]), "back");
        } else if (u.what === "copy") {
            run(["takumi", "files", "trash", "--json"].concat(u.copies), (l, c, e) => done(c, e));
        } else if (u.what === "unkeep") {
            run(["takumi", "files", "keep", u.path], (l, c, e) => done(c, e));
        }
    }

    // --- Quick acts: one at a time, each answer read once the command has finished. ---------------------
    property var queue: []
    property var doing: null
    property var doneLines: []
    property string doneErr: ""
    function run(argv, then) { queue = queue.concat([{ argv: argv, then: then }]); pump(); }
    function pump() {
        if (doing !== null || !queue.length) return;
        doing = queue[0]; queue = queue.slice(1);
        doneLines = []; doneErr = "";
        doer.command = doing.argv;
        doer.running = true;
    }
    Process {
        id: doer
        stdout: SplitParser { onRead: line => { try { store.doneLines.push(JSON.parse(line)); } catch (e) {} } }
        stderr: SplitParser { onRead: line => { if (line.trim() !== "") store.doneErr = line.trim(); } }
        onExited: code => {
            const d = store.doing;
            store.doing = null;
            // The streams may still hold the last line: the answer is read once they are drained.
            Qt.callLater(() => { if (d && d.then) d.then(store.doneLines, code, store.doneErr); store.pump(); });
        }
    }

    // Something is still being done: the window stays behind it when it is closed (files.qml).
    readonly property bool working: job !== null || transfers.length > 0 || doing !== null || queue.length > 0
    function stopJob() { transfers = []; if (mover.running) mover.signal(15); }

    // --- Copies and moves: one at a time, said as they go. --------------------------------------------
    property var transfers: []
    function transfer(argv, verb) { transfers = transfers.concat([{ argv: argv, verb: verb }]); nextTransfer(); }
    property var moved: []
    property string moveErr: ""
    function nextTransfer() {
        // running goes false before the last lines drain. Keep ownership of the
        // receipts until the exit handler releases this job.
        if (job !== null || mover.running || !transfers.length) return;
        const t = transfers[0]; transfers = transfers.slice(1);
        moved = []; moveErr = ""; moveFail = "";
        // A paste is a copy, or a move of what was cut: its first line says which.
        job = { verb: t.verb, paste: t.verb === "paste", into: "", done: 0, total: 0, name: "", items: 0, failed: 0, ended: false };
        mover.command = t.argv;
        mover.running = true;
    }
    property string moveFail: ""         // why the last item that did not go did not, in words
    function failWords(j) {
        const n = j.from.replace(/^.*\//, "");
        switch (j.reason) {
        case "gone": return Words.tr("{name} is no longer there", { name: n });
        case "move": return Words.tr("{name} could not be moved", { name: n });
        case "kept": return Words.tr("{name} was copied, but the original could not be removed", { name: n });
        default: return Words.tr("{name} could not be copied: there was not room, or it could not be read", { name: n });
        }
    }
    function moverHeard(j) {
        if (j.event === "start") job = Object.assign({}, job, { verb: job.paste ? j.verb : job.verb, into: j.into, total: j.total, items: j.items });
        else if (j.event === "progress") job = Object.assign({}, job, { done: j.done, total: j.total, name: j.name });
        else if (j.event === "item") { moved.push({ from: j.from, to: j.to }); job = Object.assign({}, job, { name: j.to.replace(/^.*\//, "") }); }
        else if (j.event === "failed") { moveFail = failWords(j); job = Object.assign({}, job, { failed: job.failed + 1 }); }
        else if (j.event === "done" || j.event === "stopped") {
            const into = j.into.replace(/^.*\//, "") || "/";
            const real = moved.filter(m => m.from !== m.to);
            if (job.verb === "move" && real.length) undos = undos.concat([{ what: "move", moves: real }]);
            if (job.verb === "copy" && real.length) undos = undos.concat([{ what: "copy", copies: real.map(m => m.to) }]);
            const n = moved.length;
            let said = job.verb === "back" ? Words.tr("Taken back")
                : job.verb === "move" ? Words.n(n, "{n} item moved to {into}", "{n} items moved to {into}", { into: into })
                                      : Words.n(n, "{n} item copied to {into}", "{n} items copied to {into}", { into: into });
            // Report the names the filesystem actually accepted. Undo can restore
            // a previous name deliberately, so it is not a collision report.
            if (job.verb === "copy" || job.verb === "move") {
                const leaf = path => path.slice(path.lastIndexOf("/") + 1);
                const numbered = real.filter(m => leaf(m.from) !== leaf(m.to));
                if (numbered.length === 1) {
                    const name = leaf(numbered[0].to);
                    if (n === 1) {
                        said = job.verb === "move"
                            ? Words.tr("Moved as {name} to {into}", { name: name, into: into })
                            : Words.tr("Copied as {name} to {into}", { name: name, into: into });
                    } else said += " · " + Words.tr("Saved as {name}", { name: name });
                } else if (numbered.length > 1) {
                    said += " · " + Words.n(numbered.length, "{n} name numbered", "{n} names numbered");
                }
            }
            // What did not go is said with it, and why.
            if (j.event === "stopped") said = j.error + " · " + said;
            words(!job.failed ? said
                  : said + " · " + (job.failed === 1 ? moveFail : Words.n(job.failed, "{n} item did not go", "{n} items did not go") + ": " + moveFail));
            if (j.into === folder && moved.length) {
                // The final watcher snapshot may already have arrived before done.
                const target = moved[moved.length - 1].to.replace(/^.*\//, "");
                pendingSelect = positions[target] === undefined ? target : "";
                if (!pendingSelect) pick(target);
            }
            // A paste has used what was cut, or found the clipboard holding something else: either way it is let go.
            if (job.paste && j.event === "done") { cut = []; cutFrom = ""; }
            job = Object.assign({}, job, { ended: true });
        }
    }
    function finishTransfer(code) {
        if (!job || job.ended) return;
        // An item line confirms the destination exists. If the worker stops
        // before its summary, only these confirmed items are safe to undo.
        if (moved.length) {
            moverHeard({event: "stopped", into: job.into,
                error: moveErr || Words.tr("It stopped before it was done")});
        } else if (code === 6 && job.paste) {
            words(Words.tr("The clipboard holds no files"));
            uncut();
        } else {
            words(moveErr || moveFail || Words.tr("It stopped before it was done: nothing more was moved or copied"));
        }
    }
    Process {
        id: mover
        stdout: SplitParser { onRead: line => { let j = null; try { j = JSON.parse(line); } catch (e) { return; } store.moverHeard(j); } }
        stderr: SplitParser { onRead: line => { if (line.trim() !== "") store.moveErr = line.trim(); } }
        onExited: code => {
            Qt.callLater(() => {
                store.finishTransfer(code);
                store.job = null;
                store.readPlaces();
                store.nextTransfer();
            });
        }
    }

    // --- The side, and Space ---------------------------------------------------------------------------
    function readPlaces() { if (!placer.running) placer.running = true; }
    Process {
        id: placer
        command: ["takumi", "files", "places"]
        stdout: StdioCollector {
            onStreamFinished: {
                let v = null;
                try { v = JSON.parse(this.text); } catch (e) { v = null; }
                // An answer that is not the side never replaces a side that was read.
                if (v && Array.isArray(v.places)) store.places = v;
            }
        }
    }
    Timer { interval: Sizes.placesEvery; running: true; repeat: true; onTriggered: { store.clock = Math.floor(Date.now() / 1000); store.readPlaces(); } }

    function peekNow() {
        const i = currentItem;
        if (!i) { peekData = null; return; }
        const p = pathOf(i);
        // A picture is drawn by the window itself, and only its size in pixels is read; anything else is read.
        if (i.kind === "picture") { peekData = { path: p, kind: "picture", size: i.size, modified: i.modified }; }
        else peekData = { path: p, kind: i.kind, size: i.size, modified: i.modified, reading: true, lang: i.lang, tint: i.tint, mark: i.mark };
        peeker.running = false;
        peeker.command = ["takumi", "files", "peek", p];
        peeker.running = true;
    }
    function togglePeek() { peeking = !peeking && currentItem !== null; if (peeking) peekNow(); }
    Process {
        id: peeker
        stdout: StdioCollector {
            onStreamFinished: {
                let v = null;
                try { v = JSON.parse(this.text); } catch (e) { v = null; }
                if (v && store.peekData && v.path === store.peekData.path) store.peekData = v;
            }
        }
        // It ended with nothing said (the file is not yours, or went as it was read): it cannot be read, rather
        // than reading for ever. One stopped for the next item is let go: the next is running by then.
        onExited: Qt.callLater(() => {
            const d = store.peekData;
            if (!peeker.running && d && d.reading && peeker.command.length && d.path === peeker.command[peeker.command.length - 1])
                store.peekData = Object.assign({}, d, { reading: false, unreadable: true });
        })
    }

    Component.onCompleted: {
        readPlaces();
        const start = Quickshell.env("TAKUMI_FILES_START") || home();
        const batch = Quickshell.env("TAKUMI_FILES_NAMES");
        if (batch) reveal(start, JSON.parse(batch), Quickshell.env("TAKUMI_FILES_DETAILS") === "1");
        else go(start, Quickshell.env("TAKUMI_FILES_SELECT") || "");
    }
}
