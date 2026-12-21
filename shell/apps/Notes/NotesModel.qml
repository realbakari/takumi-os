// Notes' state: the list as takumi notes list prints it (or takumi notes find, while something is being looked
// for), the note that is open, and what the last action said. The commands do the work (lib/notes.sh); this
// asks them, one at a time and in the order Desk.js keeps, and reads their answers. A note's text goes to
// takumi notes save on its input, never in its arguments. See docs/notes.md.
import QtQuick
import Quickshell
import Quickshell.Io
import "../Look"
import "Desk.js" as Desk

Scope {
    id: store

    // The list.
    property var notes: []                   // each as the command gives it: id, title, excerpt, when, pinned, words
    property string folder: ""               // where the notes are
    property int total: 0                    // how many there are, found or not
    property string problem: ""              // why the folder cannot be read; then nothing is listed
    property bool loaded: false              // the list has been read once
    property bool readFailed: false          // the first reading failed: the page says so, with Try again
    property string readWhy: ""              // the reason the command gave, its first line
    property string query: ""                // what is being looked for

    // The open note, as Desk.js has it.
    readonly property var desk: Desk.make()
    property string openId: ""               // its file's name; "" for a note not kept yet
    property string revision: ""             // mark belonging to the visible note
    property string keptText: ""             // its text as last read or kept
    property string title: ""
    property int words: 0
    property bool pinned: false
    property bool clash: false               // its file changed underneath: the person is asked whose to keep
    property bool moving: false              // another note is on its way: what is on show is not typed into
    property bool keeping: false
    property string said: ""                 // what the last action said
    property bool failed: false              // and whether it failed: then it is red
    property bool closing: false
    signal listRead()                        // the list was read, changed or not
    signal opened(string text)               // the window shows this text: a note's, or none for a new one
    signal missed()                          // the note asked for could not be opened
    signal leaving()                         // everything is kept: the window may go
    signal held()                            // closing was stopped: something could not be kept

    function mirror() {
        openId = desk.doc.id; revision = desk.doc.seen; keptText = desk.doc.kept; title = desk.doc.title; words = desk.doc.words;
        pinned = desk.doc.pinned; clash = desk.doc.clash;
        moving = Desk.moving(desk); keeping = Desk.keeping(desk);
    }
    function hush() { if (failed || said !== "") { said = ""; failed = false; } }
    // What an action said goes quietly after a few seconds, so the bar is back to the note's length and whether it
    // is kept. A failure stays until the next thing is done.
    onSaidChanged: if (said !== "" && !failed) quiet.restart(); else quiet.stop()
    onFailedChanged: if (failed) quiet.stop()
    Timer { id: quiet; interval: Sizes.hush; onTriggered: if (!store.failed) store.said = "" }

    // --- What the window asks for. text is always what the window holds of the open note at that moment. ---
    function keep(text) { Desk.keep(desk, text, false); pump(); }
    function keepMine(text) { Desk.keep(desk, text, true); pump(); }
    function takeTheFile() { Desk.again(desk); pump(); }
    function go(id, text) { Desk.go(desk, id, text); pump(); }
    function fresh(text) { Desk.fresh(desk, text); pump(); }
    function quit(text) { closing = true; Desk.quit(desk, text); pump(); }
    function takeOut() { Desk.takeOut(desk); pump(); }
    function pin(text, on) { Desk.keep(desk, text, false); Desk.pin(desk, on); pump(); }
    function files(text) { Desk.keep(desk, text, false); Desk.files(desk); pump(); }
    function find(what) {
        const q = what.trim();
        if (q === query) return;
        query = q;
        read();
    }

    // --- Reading the list: an answer that is not the list never replaces a list that was read. ---
    property bool again: false
    property string listed: ""
    property string listedQuery: ""          // the query whose rows are actually on screen
    Process {
        id: reader
        stderr: StdioCollector { id: readerErr; onStreamFinished: if (store.readFailed) store.readWhy = (this.text || "").trim().split("\n")[0] }
        stdout: StdioCollector {
            onStreamFinished: {
                let v = null;
                try { v = JSON.parse(this.text); } catch (e) { v = null; }
                if (v && Array.isArray(v.notes) && (v.query ?? "") === store.query) {
                    store.problem = v.problem ?? "";
                    store.folder = v.folder ?? "";
                    store.total = v.total ?? 0;
                    // The same list again (the minute's reading) is not given again: the rows stay where they are.
                    const now = JSON.stringify(v.notes);
                    if (now !== store.listed) { store.listed = now; store.notes = v.notes; }
                    store.listedQuery = store.query;
                    store.loaded = true; store.readFailed = false;
                    store.listRead();
                } else if (!store.loaded) { store.readFailed = true; store.readWhy = (readerErr.text || "").trim().split("\n")[0]; }
                if (store.again) { store.again = false; Qt.callLater(store.read); }
            }
        }
    }
    function read() {
        if (reader.running) { again = true; return; }
        reader.command = query !== "" ? ["takumi", "notes", "find", "--", query] : ["takumi", "notes", "list", "--json"];
        reader.running = true;
    }
    Timer {
        interval: Sizes.poll
        repeat: true
        running: true
        triggeredOnStart: true
        onTriggered: store.read()
    }

    // --- Doing: one command at a time. Its answer is read once it has exited and both its streams are closed.
    // What it is to keep is written to its input, which is then closed. ---
    property int runCode: -1
    property int runHeard: 0
    property string runInput: ""
    Process {
        id: runner
        stdinEnabled: true
        onStarted: {
            if (store.runInput !== "") runner.write(store.runInput);
            store.runInput = "";
            runner.stdinEnabled = false;
        }
        stdout: StdioCollector { id: runOut; onStreamFinished: { store.runHeard++; store.finish(); } }
        stderr: StdioCollector { id: runErr; onStreamFinished: { store.runHeard++; store.finish(); } }
        onExited: code => { runner.stdinEnabled = true; store.runCode = code; store.finish(); }
    }
    function pump() {
        while (desk.busy === null && !runner.running) {
            const step = Desk.next(desk);
            if (step === null) break;
            if (step.event) { tell(step.event); continue; }
            runCode = -1; runHeard = 0;
            runInput = step.input;
            runner.command = step.argv;
            runner.running = true;
        }
        mirror();
    }
    function finish() {
        if (runCode < 0 || runHeard < 2 || desk.busy === null) return;
        const code = runCode;
        runCode = -1;
        const ev = Desk.done(desk, code, runOut.text, runErr.text);
        tell(ev);
        mirror();
        if (ev.what !== "show" && ev.what !== "files") read();
        Qt.callLater(store.pump);
    }
    // What came of a job, for the person.
    function tell(ev) {
        if (ev.what === "quit") { leaving(); return; }
        if (ev.what === "fresh") { said = ""; failed = false; opened(""); return; }
        if (ev.what === "show") {
            if (ev.ok) { said = ""; failed = false; opened(ev.text); }
            else { said = ev.said || Words.tr("That note could not be opened"); failed = true; missed(); }
            return;
        }
        if (ev.what === "save") {
            if (ev.ok) { failed = false; said = ev.beside ? Words.tr("Its file had changed, so yours is a new note beside it") : ""; }
            else if (ev.code !== 7) { said = ev.said || Words.tr("The note could not be written"); failed = true; missed(); stay(); }
            return;
        }
        if (ev.what === "remove" && ev.quiet) return;
        said = ev.said || (ev.ok ? "" : Words.tr("That did not work"));
        failed = !ev.ok;
        if (!ev.ok && ev.what === "remove") stay();
    }
    function stay() { if (closing) { closing = false; held(); } }
}
