// What Ask's window knows: the assistant's engine (~/.config/takumi/intent.toml), the commands in plain words
// (takumi --manifest), the conversations Intent wrote down (~/.local/state/takumi/intent/transcript.jsonl, the
// one record: the window keeps no store of its own), and your routines (takumi routine list --json). Every
// reading has a running check and a generation, so two never overlap and a late one never wins.
import QtQuick
import Quickshell
import Quickshell.Io
import "../Look"
import "History.js" as History
import "../Look/Undo.js" as Undo

Item {
    id: book
    property string engine: ""
    property string model: ""
    readonly property bool ready: engine !== ""
    property bool engineRead: false     // the setting is read a moment after the window starts
    property var manifest: ({})         // "takumi group name" (or "takumi group") → {summary, title, risk, undo, sudo}
    property var commands: []           // the same, as takumi --manifest gave it: for the instant command
    // The steps carry their words and risk, so a conversation read before the commands were is read again after.
    onManifestChanged: parse()
    property string lastText: ""
    function parse() { runs = History.runs(lastText, AskStyle.runsKept, manifest); sync(); }
    property var runs: []               // conversations, oldest first (History.js)
    property var mine: ({})             // run ids this window started, so the others say they came from the Core
    property var routines: []
    property ListModel routineModel: ListModel {}   // the same, as {rid, json}, for the page
    property bool routinesRead: false
    property bool routinesFailed: false        // the first listing failed: the page says so, with Try again
    property string routinesWhy: ""
    readonly property string home: Quickshell.env("HOME")
    readonly property string transcript: home + "/.local/state/takumi/intent/transcript.jsonl"

    function words(line) { return History.words(manifest, line); }
    function risk(line) { return History.risk(manifest, line); }
    // How a line would go back: {how, line, stays} (Look/Undo.js).
    function undo(line) { const u = History.undo(manifest, line); return Undo.says(u.label, Undo.words(line).slice(u.from)); }
    function sudo(line) { return History.sudo(manifest, line); }
    function run(id) { return runs.find(r => r.id === id) ?? null; }
    function remember(id) { if (!id) return; const m = Object.assign({}, mine); m[id] = true; mine = m; }

    // --- The engine.
    FileView {
        path: book.home + "/.config/takumi/intent.toml"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            const t = text();
            const e = t.match(/^engine\s*=\s*"(claude|anthropic|openai|local)"/m);
            const m = t.match(/^model\s*=\s*"([^"]*)"/m);
            book.engine = e ? e[1] : "";
            book.model = m ? m[1] : "";
            book.engineRead = true;
        }
        onLoadFailed: { book.engine = ""; book.model = ""; book.engineRead = true; }
    }
    readonly property string engineWords: engine === "claude" ? "Claude Code" + (model ? " · " + model : "")  // words: an engine's name
        : engine === "anthropic" ? "Anthropic · " + (model || "claude-opus-5-5")  // words: an engine's name
        : engine === "openai" ? "OpenAI · " + (model || "gpt-5")  // words: an engine's name
        : engine === "local" ? Words.tr("This computer · {model}", { model: model }) : ""

    // --- The commands, once.
    Process {
        running: true
        command: ["takumi", "--manifest"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { const all = JSON.parse(this.text); book.commands = all; book.manifest = History.index(all); } catch (e) { console.warn("ask: manifest:", e); }
            }
        }
    }

    // --- The transcript: watched, and its last lines read again a moment after it changes.
    property bool watching: false
    FileView {
        id: watch
        path: book.transcript
        watchChanges: true
        printErrors: false
        onFileChanged: settle.restart()
        onLoaded: book.watching = true
        onLoadFailed: book.watching = false
    }
    Timer { id: settle; interval: AskStyle.settle; onTriggered: book.readTranscript() }
    property bool transcriptAgain: false
    function readTranscript() {
        if (reader.running) { transcriptAgain = true; return; }
        reader.running = true;
    }
    Process {
        id: reader
        running: true
        command: ["sh", "-c", '[ -f "$1" ] && tail -n "$2" "$1" || true', "sh", book.transcript, String(AskStyle.transcriptLines)]
        stdout: StdioCollector { onStreamFinished: { book.lastText = this.text; book.parse(); } }
        onExited: if (book.transcriptAgain) { book.transcriptAgain = false; Qt.callLater(book.readTranscript); }
    }
    readonly property bool deleting: erase.running
    signal deleted(string rid)
    signal deleteFailed(int code)
    function deleteHistory(rid) {
        if (deleting || (rid !== "--all" && !run(rid))) return;
        erase.targetId = rid;
        erase.command = ["takumi", "ask", "delete", rid];
        erase.running = true;
    }
    Process {
        id: erase
        property string targetId: ""
        onExited: code => {
            if (code !== 0) { book.deleteFailed(code); return; }
            book.deleted(targetId);
            book.readTranscript();
        }
    }
    // The conversations on screen change in place: one that grew is updated, a new one is added, and the view keeps
    // where it was. Removing an entry preserves the order of the others.
    property ListModel runModel: ListModel {}
    function sync() {
        const ids = runs.map(r => r.id);
        for (let i = runModel.count - 1; i >= 0; i--) if (ids.indexOf(runModel.get(i).rid) < 0) runModel.remove(i);
        for (let i = 0; i < runs.length; i++) {
            const js = JSON.stringify(runs[i]);
            // Interleaved runs can swap order as the transcript tail advances.
            // Keep the existing delegate, including its expanded details.
            let at = i;
            while (at < runModel.count && runModel.get(at).rid !== ids[i]) at++;
            if (at === runModel.count) runModel.insert(i, { rid: ids[i], json: js });
            else {
                if (at !== i) runModel.move(at, i, 1);
                if (runModel.get(i).json !== js) runModel.setProperty(i, "json", js);
            }
        }
    }
    // A transcript that did not exist when the window opened is watched from when it does.
    Timer { interval: 2000; repeat: true; running: !book.watching; onTriggered: { watch.reload(); book.readTranscript(); } }

    // --- Routines.
    property int routinesGen: 0
    property bool routinesAgain: false
    function readRoutines() {
        if (lister.running) { routinesAgain = true; return; }
        routinesGen++;
        lister.gen = routinesGen;
        lister.running = true;
    }
    Process {
        id: lister
        property int gen: 0
        command: ["takumi", "routine", "list", "--json"]
        stderr: StdioCollector { id: listerErr }
        stdout: StdioCollector {
            onStreamFinished: {
                if (lister.gen !== book.routinesGen) return;
                try { book.routines = JSON.parse(this.text); book.routinesRead = true; book.routinesFailed = false; }
                catch (e) {
                    if (!book.routinesRead) { book.routinesFailed = true; book.routinesWhy = (listerErr.text || "").trim().split("\n")[0]; }
                    return;   /* keep the last reading */
                }
                // In place, as the conversations are: a routine being edited keeps its open section.
                const ids = book.routines.map(r => r.id);
                for (let i = book.routineModel.count - 1; i >= 0; i--) if (ids.indexOf(book.routineModel.get(i).rid) < 0) book.routineModel.remove(i);
                for (let i = 0; i < book.routines.length; i++) {
                    const js = JSON.stringify(book.routines[i]);
                    let at = -1;
                    for (let j = i; j < book.routineModel.count; j++) if (book.routineModel.get(j).rid === ids[i]) { at = j; break; }
                    if (at < 0) book.routineModel.insert(i, { rid: ids[i], json: js });
                    else {
                        if (at !== i) book.routineModel.move(at, i, 1);
                        if (book.routineModel.get(i).json !== js) book.routineModel.setProperty(i, "json", js);
                    }
                }
            }
        }
        onExited: if (book.routinesAgain) { book.routinesAgain = false; Qt.callLater(book.readRoutines); }
    }
    Component.onCompleted: readRoutines()
}
