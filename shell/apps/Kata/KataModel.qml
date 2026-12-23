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
    readonly property int mistakes: file !== "" && shown ? shown.errors.length : 0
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

    function open(to) {
        if (busy >= 0) return;               // a plan being run keeps the page until it is done
        file = to; shown = null; now = {}; waiting = []; readFailed = false; hush();
        if (to === "") lister.running = true; else read();
    }
    function hush() { said = ""; remains = []; failed = false; sureOf = -1; }

    // --- Reading ---
    FileView {
        path: store.file
        watchChanges: true
        printErrors: false
        onFileChanged: settle.restart()
    }
    Timer { id: settle; interval: Sizes.settle; onTriggered: { store.sureOf = -1; store.read(); } }
    property bool again: false
    function read() {
        if (file === "") return;
        if (reader.running) { again = true; return; }
        reader.of = file;
        reader.command = ["takumi", "kata", "show", file, "--json"];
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
                    if (v) { store.shown = v; store.readFailed = false; store.look(); }
                    else { store.readFailed = true; store.readWhy = (readerErr.text || "").trim().split("\n")[0]; }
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
    readonly property var readings: shown && file !== "" && shown.ok ? [...new Set(shown.items.reduce((all, i) => all.concat(i.kind === "text" ? i.needs : i.of && !i.memory ? [i.of] : []), []))] : []
    Timer { interval: Sizes.poll; repeat: true; running: store.seen && store.readings.length > 0; onTriggered: store.look() }
    function look() {
        if (looker.running || readings.length === 0) return;
        looker.command = ["takumi", "kata", "read"].concat(readings);
        looker.running = true;
    }
    Process { id: looker; stdout: StdioCollector { onStreamFinished: { try { store.now = JSON.parse(this.text); } catch (e) {} } } }
    function reading(of, v) {
        if (v === "") return "–";
        if (v === "on") return Words.tr("On");
        if (v === "off") return Words.tr("Off");
        return of === "battery" || of === "brightness" || of === "volume" ? Words.tr("{n}%", { n: v }) : v;
    }

    // What the app remembers (shown.memory): a list says how many of it are not ticked.
    readonly property var memory: shown?.memory ?? {}
    function held(of) { const m = memory[of]; return !m ? "" : m.kind === "text" ? m.value : String(m.n); }
    function filled(text) { return text.replace(/\{([^}]*)\}/g, (all, of) => memory[of] ? held(of) : reading(of, now[of] ?? "")); }

    // --- Doing ---
    // What is typed in a field or ticked in a list while something runs waits its turn, so none of it is lost.
    property var waiting: []
    function keep(line, value) {
        if (busy >= 0) waiting = waiting.concat([[line, value]]);
        else press(line, value, false);
    }
    function next() {
        if (busy >= 0 || waiting.length === 0) return;
        const [line, value] = waiting[0];
        waiting = failed ? [] : waiting.slice(1);      // after one that did not work the rest is not guessed at
        if (!failed) press(line, value, false);
    }
    signal refused(int line, string value)              // what was typed and could not be kept: the field takes it back
    // line: 0 the plan, else the control or button on that line. A step that cannot be taken back asks for a second press.
    function press(line, value, risky) {
        if (busy >= 0 || !shown || !shown.ok) return;
        if (risky && sureOf !== line) { hush(); sureOf = line; return; }
        let argv = ["takumi", "kata", "run", file, "--yes", "--json", "--seen", shown.seen];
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
        failed = v ? !v.ok : code !== 0;
        remains = v ? v.left : [];
        // A slider, a switch or a change to what the app remembers (its run ends in m) shows itself; only what did not
        // work is said.
        said = !failed && (asked !== "" || (v?.id ?? "").endsWith("m")) ? "" : v ? v.words : (runnerErr.text || "").trim().split("\n").pop() || Words.tr("That did not work");
        saidBy = line;
        if (failed && asked !== "") {
            refused(line, asked);
            for (const [l, v] of waiting) refused(l, v);
        }
        look();
        read();
        Qt.callLater(next);
    }

    // --- Making and changing ---
    function create(name, app) { make(["takumi", "kata", "new", name].concat(app ? ["--app"] : [])); }
    function copy() { if (shown) make(["takumi", "kata", "new", shown.name, "--from", file]); }
    function make(argv) { if (making) return; hush(); making = true; maker.command = argv; maker.running = true; }
    Process {
        id: maker
        stdout: StdioCollector { id: made }
        stderr: StdioCollector { id: makerErr }
        onExited: code => Qt.callLater(store.settled, code)
    }
    function settled(code) {
        making = false;
        const to = made.text.trim();
        if (code === 0 && to !== "") { open(to); edit(); return; }
        failed = true; saidBy = file === "" ? -1 : 0;
        said = makerErr.text.trim().split("\n").pop() || Words.tr("That did not work");
    }
    function edit() { if (file !== "") Quickshell.execDetached(["takumi", "app", "open", "editor", file]); }
}
