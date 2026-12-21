// What the Updates window knows: what the waiting update changes (takumi update changes --json), what the last
// one changed (--last), the daily look's count (updates.json), and the update being prepared, read again while
// it runs (takumi update watch --json). The window can start one itself: takumi update as a conversation
// (Shared/Conversation.qml); the password is asked by the Core. One started elsewhere (the Palette, a terminal)
// is watched the same way. See docs/updates.md, "The Updates window".
import QtQuick
import Quickshell
import Quickshell.Io
import "../Look"
import "../Shared"

Item {
    id: store
    visible: false
    readonly property string home: Quickshell.env("HOME")
    readonly property string stateDir: home + "/.local/state/takumi"
    property var waiting: ({ count: 0, groups: [], takumi: null })
    property var last: ({ count: 0, groups: [], takumi: null })
    property var status: ({})
    property var watch: ({ live: false })
    property bool loaded: false
    property bool readFailed: false
    readonly property alias talk: talk

    readonly property bool preparing: watch.live === true || talk.live
    readonly property string end: watch.end || ""
    readonly property bool ready: !preparing && (status.ready === true || end === "ready")
    // waiting · preparing · ready · failed · current
    readonly property string mode: preparing ? "preparing" : ready ? "ready" : end === "failed" ? "failed"
        : waiting.count > 0 ? "waiting" : "current"
    readonly property bool inPlace: watch.room === "in place"
    readonly property int checked: status.checked || 0

    function reload() {
        waitingProc.running = false; waitingProc.running = true;
        lastProc.running = false; lastProc.running = true;
        statusFile.reload();
        watchProc.running = true;
    }
    function prepare() {
        if (preparing) return;
        talk.start(["takumi", "update"], Words.tr("Preparing the update"));
        poller.restart();
    }
    function look() { if (!talk.live) talk.start(["takumi", "update", "check"], Words.tr("Looking for updates")); }
    function restart() {
        if (talk.question) talk.reply("yes");
        else Quickshell.execDetached(["takumi", "power", "restart"]);
    }
    function later() { if (talk.question) talk.reply("no"); }
    function openLog() { Quickshell.execDetached(["xdg-open", stateDir + "/update.log"]); }

    // The question takumi update asks before it builds anything: pressing Prepare was the answer.
    Connections {
        target: talk
        function onQuestionChanged() {
            const q = talk.question;
            if (q && q.kind === "confirm" && !q.careful && (q.prompt === Words.tr("Prepare it?") || q.prompt === "Prepare it?")) talk.reply("yes");
        }
        function onFinished(code) { store.reload(); }
    }
    Conversation { id: talk }

    Process {
        id: waitingProc
        command: ["takumi", "update", "changes", "--json", "--fetch"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { store.waiting = JSON.parse(text); store.readFailed = false; } catch (e) { store.readFailed = true; }
                store.loaded = true;
            }
        }
        onExited: code => { if (code !== 0) { store.readFailed = true; store.loaded = true; } }
    }
    Process {
        id: lastProc
        command: ["takumi", "update", "changes", "--json", "--last"]
        stdout: StdioCollector { onStreamFinished: { try { store.last = JSON.parse(text); } catch (e) {} } }
    }
    FileView {
        id: statusFile
        path: store.stateDir + "/updates.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: { try { store.status = JSON.parse(text()); } catch (e) { store.status = {}; } }
    }
    Process {
        id: watchProc
        command: ["takumi", "update", "watch", "--json"]
        stdout: StdioCollector {
            onStreamFinished: {
                let w = null;
                try { w = JSON.parse(text); } catch (e) { return; }
                const was = store.watch.live === true;
                store.watch = w;
                if (was && w.live !== true && !talk.live) store.reload();
            }
        }
    }
    // Read again while an update runs; once a minute otherwise, so one started elsewhere is seen.
    Timer {
        id: poller
        interval: store.preparing ? Sizes.poll : 60000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: if (!watchProc.running) watchProc.running = true
    }
    Component.onCompleted: reload()
}
