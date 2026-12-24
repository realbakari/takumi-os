// The open kata, as takumi kata show prints it: read again whenever its file is saved. Every press goes to takumi kata
// run with the mark of what was on the screen (--seen), so a file changed a moment ago is read before it is run. The
// readings an app shows come from takumi kata read, every few seconds while the window is there. See docs/kata.md.
import QtQuick
import Quickshell
import Quickshell.Io
import "../Look"

Scope {
    id: store

    property bool seen: true                 // the window is there
    property string file: ""                 // the open kata; "" is the library
    property var shown: null                 // what takumi kata show says of it
    property var katas: []
    property var now: ({})                   // a reading's name → what it is
    property bool readFailed: false
    property string readWhy: ""
    readonly property string name: file !== "" && shown ? shown.name : ""
    readonly property int mistakes: shown?.errors?.length ?? 0
    readonly property bool projectFile: file.endsWith("/Main.qml")
    property bool confirmingRun: false
    readonly property string sentence: mistakes > 0 ? Words.n(mistakes, "{n} mistake", "{n} mistakes") : ""

    property int busy: -1                    // what runs: 0 the plan, a line a control or button; -1 nothing
    property string asked: ""                // the value it was given
    property int at: -1                      // the step being done, and how many are
    property int done: 0
    property string said: ""
    property var remains: []
    property bool failed: false
    property int saidBy: 0
    property int sureOf: -1                  // what is waiting for its second press: it cannot be taken back
    property bool making: false
    readonly property bool building: making && maker.prompt !== ""
    property bool stopping: false
    property string refining: ""
    property var original: null
    property bool asProject: false
    property var assets: []
    readonly property bool conflictingAssets: duplicateNames(assets)
    readonly property bool choosing: picker.running
    signal created()

    // What is being built, while it is (takumi kata build --progress). Text to read, never loaded or saved from here.
    property string phase: ""                // "", thinking, writing, checking
    property var written: []                 // the files so far: { path, bytes }
    property string writingTo: ""            // the one being written
    property int elapsed: 0                  // seconds since it began, and since the last word of it
    property int silent: 0
    property string wish: ""                 // a change asked for meanwhile: made when this one is saved
    property string wishFor: ""              // the kata it was asked of, once that is saved: never made to another
    property string unsent: ""               // one still being typed when it was
    property var texts: ({})
    signal grew(string path, string piece)
    signal restarted()
    signal returned(string text)             // a request that was not carried out, to edit and send again

    function open(to) {
        if (busy >= 0 || waiting.length || making || choosing) return;
        const left = to !== wishFor ? wish : "";
        if (left) wish = "";
        refining = "";
        original = null;
        file = to; shown = null; now = {}; readFailed = false; hush();
        if (to === "") lister.running = true; else read();
        if (left) returned(left);            // left before it was made: to send again, or not
    }
    function hush() { said = ""; remains = []; failed = false; sureOf = -1; confirmingRun = false; }

    // --- Reading ---
    FileView {
        path: store.file
        watchChanges: true
        printErrors: false
        onFileChanged: { store.confirmingRun = false; settle.restart(); }
    }
    Timer { id: settle; interval: Sizes.settle; onTriggered: { store.sureOf = -1; store.read(); } }
    property bool again: false
    function read() {
        if (file === "") return;
        if (reader.running) { again = true; return; }
        reader.of = file;
        reader.command = projectFile ? ["takumi", "kata", "project", "show", file, "--json"] : ["takumi", "kata", "show", file, "--json"];
        reader.running = true;
    }
    Process {
        id: reader
        property string of: ""
        stderr: StdioCollector { id: readerErr }
        stdout: StdioCollector {
            onStreamFinished: {
                let v = null;
                try { v = JSON.parse(this.text); } catch (e) { v = null; }
                if (reader.of === store.file) {
                    if (v && (!store.projectFile || v.kind === "project" && v.file === store.file
                               && v.seen && Array.isArray(v.files) && v.files.length)) {
                        if (store.confirmingRun && store.shown?.seen !== v.seen) store.confirmingRun = false;
                        store.shown = v; store.readFailed = false; store.look();
                        if (store.wish) Qt.callLater(store.granted);
                    } else {
                        store.confirmingRun = false;
                        store.readFailed = true;
                        store.readWhy = (readerErr.text || "").trim().split("\n")[0];
                    }
                }
                if (store.again || reader.of !== store.file) { store.again = false; Qt.callLater(store.read); }
            }
        }
    }
    Process {
        id: lister
        command: ["takumi", "kata", "list", "--json"]
        stdout: StdioCollector { onStreamFinished: { try { store.katas = JSON.parse(this.text); } catch (e) { store.katas = []; } } }
    }

    // --- What is so now ---
    readonly property var readings: shown && file !== "" && !projectFile && shown.ok ? [...new Set(shown.items.reduce((all, i) => all.concat(i.kind === "text" || i.kind === "metric" ? i.needs : i.of && !i.memory ? [i.of] : []), []))] : []
    Timer { interval: Sizes.poll; repeat: true; running: store.seen && store.readings.length > 0; onTriggered: store.look() }
    function look() {
        if (looker.running) { looker.again = true; return; }
        if (readings.length === 0) return;
        looker.again = false;
        looker.command = ["takumi", "kata", "read"].concat(readings);
        looker.running = true;
    }
    Process {
        id: looker
        property bool again: false
        stdout: StdioCollector {
            onStreamFinished: {
                if (looker.again) { Qt.callLater(store.look); return; }
                try { store.now = JSON.parse(this.text); } catch (e) { store.now = {}; }
            }
        }
    }
    function reading(of, v) {
        if (v === "") return "–";
        if (v === "on") return Words.tr("On");
        if (v === "off") return Words.tr("Off");
        return of === "battery" || of === "brightness" || of === "volume" ? Words.tr("{n}%", { n: v }) : v;
    }

    // What the app remembers (shown.memory): a list says how many of it are not ticked.
    readonly property var memory: shown?.memory ?? {}
    function held(of) { const m = memory[of]; return !m ? "" : m.kind === "text" ? m.value : String(m.n); }
    function lines(of) { const v = memory[of]?.value; return Array.isArray(v) ? v : []; }
    function filled(text) { return text.replace(/\{([^}]*)\}/g, (all, of) => memory[of] ? held(of) : reading(of, now[of] ?? "")); }

    // --- Doing ---
    // Keep the target and its mark together. A save in the editor can put another field on the very same line.
    property var waiting: []
    property var writing: null
    property var drafts: []
    readonly property var unsaved: drafts.filter(d => d.file === file)
    function target(line) { return shown?.items?.find(i => i.line === line); }
    function sameField(d) {
        const i = target(d.line);
        return !!shown?.ok && !readFailed && d.file === file && i?.kind === d.kind && i.of === d.of && i.holds === d.holds && i.text === d.text;
    }
    function keep(line, value) {
        const i = target(line);
        if (!shown?.ok || readFailed || !i || !["field", "list", "choice"].includes(i.kind)) return false;
        if (i.kind === "choice" && !i.options.includes(value)) return false;
        const d = { file, line, value, kind: i.kind, of: i.of, holds: i.holds, text: i.text, seen: i.seen };
        if (i.kind === "field" && unsaved.length) drafts = drafts.concat([d]);
        else { waiting = waiting.concat([d]); next(); }
        return true;
    }
    function revise(value) {
        drafts = drafts.map(d => d === unsaved[0] ? Object.assign({}, d, { value }) : d);
    }
    function discard() {
        drafts = drafts.filter(d => d !== unsaved[0]);
        hush();
    }
    function retry(value) {
        const d = unsaved[0];
        if (busy >= 0 || waiting.length || !d || !sameField(d) || (!value && d.holds !== "text")) return;
        discard();
        waiting = [Object.assign({}, d, { value, seen: target(d.line).seen })];
        next();
    }
    function recover() {
        // Never replay ticks or removals after a failure. The oldest refused field is edited separately,
        // leaving whatever is being typed in the original box alone.
        drafts = waiting.filter(d => d.kind === "field").concat(drafts);
        waiting = [];
    }
    function next() {
        if (busy >= 0 || waiting.length === 0) return;
        const d = waiting[0];
        if (!sameField(d) || !d.seen || target(d.line).seen !== d.seen) {
            recover();
            failed = true; saidBy = 0;
            said = Words.tr("It changed since you looked: read it again first");
            return;
        }
        waiting = waiting.slice(1);
        writing = d;
        press(d.line, d.value, false);
    }
    signal refused(int line)
    // line: 0 the plan, else the control or button on that line. A step that cannot be taken back asks for a second press.
    function press(line, value, risky) {
        if (busy >= 0 || !shown?.ok || readFailed) return;
        const mark = line > 0 ? target(line)?.seen : shown.seen;
        if (!mark) return;
        if (risky && sureOf !== line) { hush(); sureOf = line; return; }
        let argv = ["takumi", "kata", "run", file, "--yes", "--json", "--seen", mark];
        if (risky) argv.push("--sure");
        if (line > 0) argv = argv.concat(["--item", String(line)]);
        if (value !== "") argv = argv.concat(["--value", value]);
        start(line, value, argv);
    }
    function undo() { if (busy < 0 && shown) start(0, "", ["takumi", "kata", "undo", "--of", file, "--json"]); }
    function stop() { if (runner.running) runner.signal(15); }   // it hears it, and puts back what the plan says it does
    function start(line, value, argv) {
        hush();
        busy = line; asked = value; at = -1; done = 0; saidBy = line;
        runner.heard = null;
        runner.command = argv;
        runner.running = true;
    }
    Process {
        id: runner
        property var heard: null
        stderr: StdioCollector { id: runnerErr }
        stdout: SplitParser {
            onRead: line => {
                let v = null;
                try { v = JSON.parse(line); } catch (e) { return; }
                if (v.at !== undefined) { store.at = v.at; store.done = v.at - 1; } else runner.heard = v;
            }
        }
        onExited: code => Qt.callLater(store.finish, code)
    }
    function finish(code) {
        const v = runner.heard, line = busy;
        busy = -1; at = -1;
        failed = !v?.ok || code !== 0;
        remains = v?.left ?? [];
        // A slider, a switch or a change to what the app remembers (its run ends in m) shows itself; only what did not
        // work is said.
        said = !failed && (asked !== "" || (v?.id ?? "").endsWith("m")) ? "" : v ? v.words : (runnerErr.text || "").trim().split("\n").pop() || Words.tr("That did not work");
        saidBy = line;
        if (failed) {
            // The draft already holds the entire entry. A long echoed step can bury the reason for refusal.
            if (writing?.kind === "field" && asked.length > 60)
                said = said.replace(asked, () => Array.from(asked).slice(0, 40).join("") + "…");
            if (writing) waiting = [writing].concat(waiting);
            recover();
            refused(line);
        }
        writing = null;
        look();
        read();
        next();
    }

    // Project source is never imported by this window. Inspect, edit and pin all work without running it.
    function project(name) { make(["takumi", "kata", "project", "new", name]); }
    function folder() {
        if (projectFile && shown?.folder) Quickshell.execDetached(["takumi", "app", "open", "files", shown.folder]);
    }
    function projectAction(action) {
        if (!projectFile || shown?.file !== file || readFailed || busy >= 0 || making) return;
        if (action === "run") { hush(); confirmingRun = true; return; }
        if (action === "confirm" ? !confirmingRun : action !== "pin" && action !== "unpin") return;
        hush();
        busy = 0; saidBy = 0;
        projectTask.launch = action === "confirm";
        const options = projectTask.launch ? ["run", file, "--yes", "--seen", shown.seen] : [action, file];
        projectTask.command = ["takumi", "kata", "project"].concat(options);
        projectTask.running = true;
    }
    Process {
        id: projectTask
        property bool launch: false
        stderr: StdioCollector { id: projectErr }
        onExited: code => Qt.callLater(store.projectFinished, code)
    }
    function projectFinished(code) {
        busy = -1;
        failed = code !== 0;
        said = failed ? projectErr.text.trim() || Words.tr("That did not work") : projectTask.launch ? Words.tr("Project started") : "";
        if (!projectTask.launch || failed) read();
    }

    // --- Making and changing ---
    function create(name, app) { make(["takumi", "kata", "new", name].concat(app ? ["--app"] : [])); }
    function copy() { if (shown) make(["takumi", "kata", "new", shown.name, "--from", file]); }
    // typed: a change written on its page, taken along to where files can be added to it.
    function refine(typed) {
        if (!shown || readFailed || busy >= 0 || making || choosing || waiting.length) return;
        const from = file, draft = shown;
        const along = [wish, (typed ?? "").trim()].filter(t => t).join("\n\n");
        if (along) { wish = ""; unsent = along; }
        open("");
        original = draft;
        refining = from;
    }
    // Files are copied to the project root, even when chosen from different folders.
    function duplicateNames(paths) {
        return new Set(paths.map(path => path.split("/").pop())).size !== paths.length;
    }
    function chooseAssets() {
        if (file || choosing || making || (refining && original?.kind !== "project")) return;
        hush();
        picker.running = true;
    }
    Process {
        id: picker
        command: ["takumi", "files", "choose", "--several", "--title", Words.tr("Add files…"),
                  "--type", Words.tr("Files"), "json,csv,txt,md,png,jpg,jpeg,webp"]
        stdout: StdioCollector { id: selectedAssets }
        onExited: code => {
            if (code === 1) return;
            const picked = selectedAssets.text.split("\n").filter(path => path !== "");
            if (code !== 0 || picked.length === 0 || picked.some(path => !path.startsWith("/"))) {
                store.saidBy = -1;
                store.failed = true;
                store.said = Words.tr("Could not choose files");
                return;
            }
            store.assets = [...new Set(store.assets.concat(picked))];
            store.asProject = true;
        }
    }
    function build(name, description) {
        if (file !== "" || choosing || conflictingAssets || !description.trim() || Array.from(description).length > 4000) return;
        const options = refining ? ["--from", refining] : [asProject || assets.length ? "--project" : "--auto"];
        for (const path of assets) options.push("--asset", path);
        make(["takumi", "kata", "build", name.trim(), "--progress"].concat(options), description);
    }
    // Ask for a change to the project that is open, from its own page. The new copy opens when it is ready.
    function change(description) {
        if (!description.trim() || Array.from(description).length > 4000) return false;
        refine();
        if (!refining) return false;
        build("", description);
        return building;
    }
    function takeUnsent() {
        if (wish) return "";                 // the next build shows it again
        const text = unsent;
        unsent = "";
        return text;
    }
    function granted() {
        if (!wish || making || file === "" || file !== wishFor || !shown || readFailed) return;
        const text = wish;
        wish = "";
        if (!change(text)) { failed = true; saidBy = 0; said = Words.tr("That did not work"); }
    }
    function heard(line) {
        let v = null;
        if (line.startsWith("{")) try { v = JSON.parse(line); } catch (e) { return; }
        if (!v) { if (line.trim()) maker.made = line.trim(); return; }
        silent = 0;
        if (v.phase) phase = v.phase;
        if (v.again) { texts = {}; written = []; writingTo = ""; restarted(); }
        if (v.file === undefined) return;
        const path = v.file || Words.tr("Draft");
        texts[path] = (texts[path] ?? "") + v.add;
        const row = { path, bytes: texts[path].length };
        written = written.some(f => f.path === path) ? written.map(f => f.path === path ? row : f) : written.concat([row]);
        // Said before the page turns to a new file, which it then reads whole.
        grew(path, v.add);
        writingTo = path;
    }
    Timer {
        interval: 1000; repeat: true; running: store.building
        property double since: 0
        onRunningChanged: if (running) since = Date.now()
        onTriggered: { store.elapsed = Math.round((Date.now() - since) / 1000); store.silent++; }
    }
    function stopBuild() {
        if (!building || stopping) return;
        stopping = true;
        if (maker.running) maker.signal(15);
    }
    function make(argv, prompt) {
        if (making || busy >= 0) return;
        hush();
        stopping = false;
        phase = ""; texts = {}; written = []; writingTo = ""; elapsed = 0; silent = 0;
        maker.made = "";
        maker.prompt = prompt || "";
        maker.stdinEnabled = maker.prompt !== "";
        making = true;
        maker.command = argv;
        maker.running = true;
    }
    Process {
        id: maker
        property string prompt: ""
        property string made: ""
        onStarted: {
            if (store.stopping) maker.signal(15);
            else if (prompt !== "") write(prompt);
            stdinEnabled = false;
        }
        stdout: SplitParser { onRead: line => store.heard(line) }
        stderr: StdioCollector { id: makerErr }
        onExited: code => Qt.callLater(store.settled, code)
    }
    function settled(code) {
        const generated = building, request = maker.prompt;
        making = false;
        maker.prompt = "";
        const to = maker.made;
        // Nothing typed is lost: the request comes back, with the change asked for meanwhile under it.
        if (generated && (stopping || code !== 0 || to === "")) {
            returned([request, wish, unsent.trim()].filter(t => t).join("\n\n"));
            wish = unsent = "";
        }
        if (stopping) {
            stopping = false;
            saidBy = -1; said = Words.tr("Stopped");
            lister.running = true;
            return;
        }
        if (code === 0 && to !== "") {
            created();
            wishFor = to;
            open(to);
            if (!generated) edit();
            return;
        }
        failed = true; saidBy = file === "" ? -1 : 0;
        said = makerErr.text.trim().split("\n").pop() || Words.tr("That did not work");
    }
    function edit(path) {
        if (!file || confirmingRun || readFailed) return;
        if (path && (!projectFile || !shown?.files?.some(f => f.kind === "source" && f.path === path))) return;
        Quickshell.execDetached(["takumi", "app", "open", "editor", path ? shown.folder + "/" + path : file]);
    }
}
