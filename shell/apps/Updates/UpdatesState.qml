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

    // An update the window started is preparing from the press until takumi update says how it ended; its last
    // question (restart now?) is then the Ready view's, not the step rail's. A look (Look now) is not an update.
    property bool updating: false
    property bool windowVisible: true
    property real pressedAt: 0
    readonly property string end: watch.end || ""
    readonly property bool ended: end === "ready" || end === "done" || end === "failed" || end === "cancelled"
    readonly property bool preparing: watch.live === true || (talk.live && updating && !ended)
    // Rooms (takumi room enabled): without them an update happens in place and cannot be undone.
    property bool rooms: true
    readonly property bool ready: !preparing && (status.ready === true || end === "ready")
    // The last look counted updates the list does not explain (an older look kept only their number, or the list is
    // gone): never "Up to date" then, whatever the list says. The window looks again by itself, once, which settles both.
    readonly property bool unlisted: loaded && !(waiting.count > 0) && (status.count || 0) > 0
    property bool lookedAgain: false
    onUnlistedChanged: if (unlisted && !lookedAgain && !talk.live && !preparing && !ready) { lookedAgain = true; look(); }
    property real now: Date.now() / 1000
    readonly property real checked: Number.isInteger(status.checked) && status.checked > 0 && status.checked <= now ? status.checked : 0
    readonly property bool current: status.count === 0 && checked > 0 && now - checked < 86400
    // Failure to check is distinct from a failed installation. Retry the check
    // without ever offering to install a cached list as if it were fresh.
    property bool checkFailed: false
    readonly property string mode: preparing ? "preparing" : ready ? "ready" : end === "failed" ? "failed"
        : talk.live ? "checking" : checkFailed || status.checkError ? "checkFailed"
        : !loaded || readFailed ? "unknown" : waiting.count > 0 ? "waiting" : unlisted ? "unlisted"
        : current ? "current" : checked > 0 ? "stale" : "unknown"
    readonly property bool inPlace: watch.room === "in place"

    property bool waitingAgain: false
    property bool lastAgain: false
    function readWaiting() {
        if (waitingProc.running) waitingAgain = true;
        else waitingProc.running = true;
    }
    function readChanges(previous, code, text) {
        if (previous ? lastAgain : waitingAgain) {
            if (previous) { lastAgain = false; lastProc.running = true; }
            else { waitingAgain = false; waitingProc.running = true; }
            return;
        }
        let changes = null;
        if (code === 0) {
            try { changes = JSON.parse(text); } catch (e) {}
        }
        const valid = !!changes && Number.isInteger(changes.count) && changes.count >= 0 && Array.isArray(changes.groups);
        if (previous) {
            if (valid) last = changes;
        } else {
            if (valid) waiting = changes;
            readFailed = !valid;
            loaded = true;
        }
    }
    function reload() {
        readWaiting();
        if (lastProc.running) lastAgain = true;
        else lastProc.running = true;
        statusFile.reload();
        watchProc.running = true;
    }
    function prepare() {
        if (preparing || talk.live) return;
        updating = true; pressedAt = Date.now() / 1000;
        // Until takumi update writes its first step, the reading from the last one is not this one's.
        // talk.live covers startup. Only a real watcher reading can keep
        // the progress view open after a cancellation or failed start.
        watch = ({ live: false, step: "", end: "" });
        talk.start(["takumi", "update"], Words.tr("Preparing the update"));
        poller.restart();
    }
    function look() {
        if (talk.live) return;
        checkFailed = false;
        talk.start(["takumi", "update", "check"], Words.tr("Looking for updates"));
    }
    function restart() {
        if (talk.question) talk.reply("yes");
        else Quickshell.execDetached(["takumi", "power", "restart"]);
    }
    function later() { if (talk.question) talk.reply("no"); }
    function openLog() { Quickshell.execDetached(["xdg-open", stateDir + "/update.log"]); }

    function answerPrompt() {
        const q = talk.question;
        if (!q) return;
        // A restart, retry or space question can arrive after the window closed.
        if (!windowVisible) { talk.reply("no"); return; }
        if (q.kind === "confirm" && !q.careful && (q.prompt === Words.tr("Prepare it?") || q.prompt === "Prepare it?")) talk.reply("yes");
    }
    // The question takumi update asks before it builds anything: pressing Prepare was the answer.
    Connections {
        target: talk
        function onQuestionChanged() { store.answerPrompt(); }
        function onFinished(code) {
            store.checkFailed = !store.updating && code !== 0;
            store.updating = false;
            store.reload();
        }
    }
    Conversation { id: talk }

    Process {
        id: waitingProc
        command: ["takumi", "update", "changes", "--json", "--fetch"]
        stdout: StdioCollector { id: waitingOut }
        onExited: code => store.readChanges(false, code, waitingOut.text)
    }
    Process {
        id: lastProc
        command: ["takumi", "update", "changes", "--json", "--last"]
        stdout: StdioCollector { id: lastOut }
        onExited: code => store.readChanges(true, code, lastOut.text)
    }
    FileView {
        id: statusFile
        printErrors: false
        path: store.stateDir + "/updates.json"
        watchChanges: true
        onFileChanged: {
            // A retry from Computer Health, the timer or a terminal can supersede
            // this window's previous error while the window stays open.
            store.checkFailed = false;
            reload();
            if (!talk.live) store.readWaiting();
        }
        onLoaded: {
            store.now = Date.now() / 1000;
            try { store.status = JSON.parse(text()) || {}; } catch (e) { store.status = {}; }
        }
        onLoadFailed: store.status = ({})
    }
    Process {
        id: watchProc
        command: ["takumi", "update", "watch", "--json"]
        stdout: StdioCollector {
            onStreamFinished: {
                let w = null;
                try { w = JSON.parse(text); } catch (e) { return; }
                if (!w || typeof w.live !== "boolean") return;
                const was = store.watch.live === true;
                // A step file older than the press is the last update's: keep waiting for this one's.
                if (store.updating && (w.started || 0) < Math.floor(store.pressedAt)) return;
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
        onTriggered: {
            store.now = Date.now() / 1000;
            if (!watchProc.running) watchProc.running = true;
        }
    }
    Process {
        id: roomsProc
        command: ["takumi", "room", "enabled"]
        onExited: code => store.rooms = code === 0
    }
    Component.onCompleted: { reload(); roomsProc.running = true; }
}
