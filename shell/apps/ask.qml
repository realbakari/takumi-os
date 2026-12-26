//@ pragma NativeTextRendering
// Ask: Intent, the assistant, as a window of its own (docs/routines.md, docs/intent.md). Talk or type; each step
// Intent proposes is a card with what it will run in plain words and its risk, and a step that changes the
// system waits for Approve or Skip; what it printed comes in under it, and the conversation is the one Intent
// writes down. After one that worked, Keep as a routine saves its steps to run again, and the Routines page
// lists them; the Models page shows the models the assistant can run on this computer, against its memory. The
// window shows and asks; the work is done by takumi intent ask, takumi routine and takumi model.
// Launched by takumi ask open (`qs -p shell/apps/ask.qml`), standalone like the Lock: a shell restart never
// takes a conversation with it.
import QtQuick
import Quickshell
import Quickshell.Io
import "Look"
import "Parts"
import "Shared"
import "Ask"

ShellRoot {
    id: root
    property string page: ["routines", "models"].includes(Quickshell.env("TAKUMI_ASK_PAGE")) ? Quickshell.env("TAKUMI_ASK_PAGE") : "ask"
    property string why: ""              // why Intent could not be asked: it is not set up
    property string about: Quickshell.env("TAKUMI_ASK_ABOUT") || ""   // a picture the next question is about; its words go with it
    property string waitingRequest: ""   // asked while a conversation was still going, or before the assistant's setting is read

    AskState {
        id: askStore
        onEngineReadChanged: {
            const next = root.waitingRequest;
            root.waitingRequest = "";
            if (next) Qt.callLater(() => root.ask(next));
        }
    }
    Talk {
        id: askTalk
        onRunIdChanged: askStore.remember(askTalk.runId)
        onFinished: code => root.ended(code)
    }
    Ear { id: askEar; onHeard: words => root.ask(words) }
    onPageChanged: if (page !== "ask" && askEar) askEar.cancel()
    Connections {
        target: askTalk
        function onLiveChanged() { if (askTalk.live) askEar.cancel(); }
    }

    function ask(text) {
        text = String(text || "").trim();
        if (!text) return;
        page = "ask";
        if (!askStore.engineRead) { waitingRequest = text; return; }   // asked as the window opens: a moment early, not lost
        if (!askStore.ready) { why = ""; return; }      // the page offers to set the assistant up
        if (askTalk.live) { waitingRequest = text; return; }
        const with_ = about ? ["--about", about] : [];
        about = "";
        askTalk.start(["takumi", "intent", "ask"].concat(with_, [text]), { kind: "ask", request: text, at: new Date().toISOString() });
    }
    function runRoutine(id, name, from) {
        if (askTalk.live) return;
        page = "ask";
        const argv = ["takumi", "routine", "run", id];
        if (from > 1) argv.push("--from", String(from));
        askTalk.start(argv, { kind: "routine", routine: name, request: name, at: new Date().toISOString() });
    }
    // A reading's verb ("Stop charging at 80%"), pressed: the takumi line it names runs here, where it can ask.
    function act(argv, words) {
        if (askTalk.live || !Array.isArray(argv) || argv[0] !== "takumi") return;
        page = "ask";
        askTalk.start(argv, { kind: "act", request: words, at: new Date().toISOString() });
    }
    function setUp(engine) {
        if (askTalk.live) return;
        askTalk.start(engine ? ["takumi", "intent", "setup", engine] : ["takumi", "intent", "setup"], { kind: "setup" });
    }
    function runModel(argv, name) {
        if (askTalk.live) return;
        askTalk.start(argv, { kind: "model", request: name, at: new Date().toISOString() });
    }
    // A change you approved is running: closing the window does not cut it in half.
    readonly property bool changing: askTalk.live && !askTalk.stopped && askTalk.question === null && askTalk.cards.some(c => c.state === "running" && (c.risk ?? 0) > 0)
    onChangingChanged: if (!changing && !win.visible && askTalk.live) Qt.callLater(() => { if (!win.visible && askTalk.question !== null) askTalk.stop(); })
    function leave() { if (!askTalk.live) Qt.quit(); }        // else once it has ended (ended)
    function ended(code) {
        if (!win.visible) {
            if (askTalk.said) Quickshell.execDetached(["takumi", "notice", "cmd", Words.tr("Ask"), askTalk.said]);
            Qt.quit();
            return;
        }
        if (askTalk.stopped) waitingRequest = "";
        // 3: the assistant is not set up (no engine, no key, Claude Code missing): the page offers it, saying why.
        if (askTalk.meta.kind === "ask" && code === 3) why = askTalk.said;
        if ((askTalk.meta.kind === "setup" || askTalk.meta.kind === "model") && code === 0) why = "";
        if (askTalk.meta.kind === "routine") askStore.readRoutines();
        askStore.readTranscript();
        if (waitingRequest) {
            const next = waitingRequest, generation = askTalk.generation;
            waitingRequest = "";
            Qt.callLater(() => { if (!askTalk.stopped && askTalk.generation === generation) root.ask(next); });
        }
    }
    Component.onCompleted: {
        const asked = Quickshell.env("TAKUMI_ASK_REQUEST") || "";
        if (asked) Qt.callLater(() => root.ask(asked));
    }

    AppWindow {
        id: win
        title: "Ask"  // words: the window's title is its desktop entry's Name, so the Core names it
        preferredWidth: AskStyle.windowWidth
        preferredHeight: AskStyle.windowHeight
        color: Theme.background
        toolbar: Header {
            page: root.page
            waitingForReply: !!askTalk.question
            subject: root.page === "ask" ? askPage.subject : ""
            engine: root.page === "ask" ? "" : askStore.engineWords
            waiting: askStore.routines.filter(r => r.last && r.last.result === "waiting").length
            onPick: p => { root.page = p; if (p === "ask") askPage.focusField(); }
        }
        // Closing the window ends it: a conversation still going is stopped, and nothing listens any more. A change you
        // approved is let finish first, without the window, and the Core says how it ended; the next question then stops it.
        onVisibleChanged: if (!visible) { askEar.cancel(); if (!root.changing) askTalk.stop(); root.leave(); }

        FocusScope {
            anchors.fill: parent
            focus: true
            // The window's own keys, wherever the focus stands, the title bar too.
            Shortcut { sequence: "Ctrl+B"; enabled: root.page === "ask"; onActivated: askPage.toggleHistory() }
            Shortcut { sequence: "Ctrl+F"; enabled: root.page === "ask"; onActivated: askPage.searchHistory() }
            Shortcut { sequence: "Escape"; enabled: root.page === "ask" && askTalk.live && !askTalk.stopped && askTalk.question === null; onActivated: askTalk.stop() }
            Shortcut { sequence: "Ctrl+1"; onActivated: { root.page = "ask"; askPage.focusField(); } }
            Shortcut { sequence: "Ctrl+2"; onActivated: root.page = "routines" }
            Shortcut { sequence: "Ctrl+3"; onActivated: root.page = "models" }
            Shortcut { sequence: "PgUp"; enabled: root.page === "ask"; onActivated: askPage.turn(-1) }
            Shortcut { sequence: "PgDown"; enabled: root.page === "ask"; onActivated: askPage.turn(1) }
            Shortcut { sequence: "Ctrl+Home"; enabled: root.page === "ask"; onActivated: askPage.turn(-Infinity) }
            Shortcut { sequence: "Ctrl+End"; enabled: root.page === "ask"; onActivated: askPage.turn(Infinity) }

            AskPage {
                id: askPage
                anchors.fill: parent
                maximumMeasure: preferences.measure
                visible: root.page === "ask"
                store: askStore
                about: root.about
                onAboutDropped: root.about = ""
                talk: askTalk
                ear: askEar
                why: root.why
                onAsk: text => root.ask(text)
                onSetUp: engine => root.setUp(engine)
                onGoOn: (routine, step) => root.runRoutine(routine, routine, step)
                onOpenRoutines: root.page = "routines"
                onOpenModels: root.page = "models"
                onAct: (argv, words) => root.act(argv, words)
            }
            AskPreferences {
                id: preferences
                talk: askTalk
                anchors.fill: parent
                visible: root.page === "preferences"
                onDismiss: { root.page = "ask"; askPage.focusField(); }
            }
            RoutinesPage {
                anchors.fill: parent
                visible: root.page === "routines"
                store: askStore
                onRunIt: (id, name, from) => root.runRoutine(id, name, from)
                onAsk: { root.page = "ask"; askPage.focusField(); }
            }
            ModelsPage {
                anchors.fill: parent
                visible: root.page === "models"
                talk: askTalk
                onRun: (argv, name) => root.runModel(argv, name)
            }
        }
    }

    // takumi ask open, when the window is open already: qs -p <this file> ipc call ask page routines|models | about <picture> | request <words>
    // (not "show" or "listen": qs keeps those words for itself).
    IpcHandler {
        target: "ask"
        function page(which: string): void { root.page = ["routines", "models"].includes(which) ? which : "ask"; }
        function about(path: string): void { root.page = "ask"; root.about = path; askPage.focusField(); }
        function request(words: string): void { root.ask(words); }
    }
}
