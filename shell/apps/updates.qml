//@ pragma NativeTextRendering
// Updates: what an update changes, the update being made, and what the last one brought, in one window.
// Waiting: the count as the number that matters, a line of what is in it, Prepare the update, and every
// change: Takumi's own in sentences, then each package with its versions. Preparing: the steps on a rail with
// the one it is on and its clock, every package as a tick that fills as it downloads and installs, and
// pacman's last lines. Ready: restart to use it. After the restart, what went in. A window of its own (qs -p,
// started by takumi update open; the bar's update door opens it). The commands do the work: takumi update,
// takumi update changes, takumi update watch. See docs/updates.md, "The Updates window".
//
//   qs -p <this file> ipc call updates go     the open window comes back
import QtQuick
import Quickshell
import Quickshell.Io
import "Look"
import "Parts"
import "Shared"
import "Updates"

ShellRoot {
    id: root

    UpdatesState { id: store; windowVisible: win.visible }
    readonly property alias updates: store       // for test/updates' render, as for any reader
    readonly property alias appWindow: win
    property real now: Date.now() / 1000
    Timer { interval: 1000; running: store.preparing; repeat: true; onTriggered: root.now = Date.now() / 1000 }

    IpcHandler {
        target: "updates"
        function go(): void { win.visible = true; store.reload(); }
    }

    function clock(s) {
        s = Math.max(0, Math.floor(s));
        const m = Math.floor(s / 60), r = s % 60;
        return m >= 60 ? Math.floor(m / 60) + ":" + String(m % 60).padStart(2, "0") + ":" + String(r).padStart(2, "0")
                       : m + ":" + String(r).padStart(2, "0");
    }
    readonly property string checkTitle: {
        switch (store.mode) {
        case "checking": return Words.tr("Looking for updates");
        case "checkFailed": return Words.tr("Check failed");
        case "current": return Words.tr("No updates waiting");
        case "unlisted": return Words.n(store.status.count, "{n} update", "{n} updates");
        case "stale": return Words.tr("Check again");
        default: return store.loaded && !store.readFailed ? Words.tr("Not checked yet") : "";
        }
    }
    function checkDetail() {
        if (store.mode === "checkFailed") {
            if (store.checkFailed && store.talk.said) return store.talk.said;
            switch (store.status.checkError) {
            case "mirrors": return Words.tr("The package mirrors did not answer: try again when the internet works");
            case "repository": return Words.tr("Could not check the Takumi repository. Try again later.");
            case "tool": return Words.tr("Looking for updates needs pacman-contrib");
            default: return Words.tr("The last update check failed. Try again.");
            }
        }
        if (store.mode === "current" && store.talk.ended && !store.talk.failed && store.talk.said) return store.talk.said;
        if (store.mode === "checking") return "";
        if (!store.checked) return Words.tr("Look for updates to see what is available.");
        const date = new Date(store.checked * 1000);
        return Words.tr("Looked at {time}", { time: Words.date(date, "d MMMM") + " · " + Style.formatTime(date) });
    }
    // "Takumi itself · 2 apps · the kernel · 31 libraries and tools": what is in it, in the words of its groups.
    function inIt(c) {
        const parts = [];
        if (c.takumi) parts.push(Words.tr("Takumi itself"));
        for (const g of c.groups || []) {
            const n = g.items.length;
            if (g.id === "apps") parts.push(Words.n(n, "{n} app", "{n} apps"));
            else if (g.id === "system") parts.push(g.items.some(i => /^linux(-lts|-zen|-hardened)?$/.test(i.package)) ? Words.tr("the kernel") : Words.n(n, "{n} part of the system", "{n} parts of the system"));
            else if (g.id === "underneath") parts.push(Words.n(n, "{n} library or tool", "{n} libraries and tools"));
        }
        return parts.join(" · ");
    }
    readonly property var stepWords: ({
        space: Words.tr("Room on the disk"), takumi: Words.tr("Takumi itself"), snapshot: Words.tr("A new system beside yours"),
        upgrade: Words.tr("Downloading and installing"), install: Words.tr("Takumi’s new version"),
        stage: Words.tr("Ready to start"), migrate: Words.tr("Your settings") })

    AppWindow {
        id: win
        title: "Updates"  // words: the window's title, which the Core matches to the app
        preferredWidth: Sizes.windowWidth
        preferredHeight: Sizes.windowHeight
        minimumSize: Qt.size(Style.space(460), Style.space(420))
        color: Theme.background
        // Closing it while an update it started runs only hides it: the update goes on, and the window ends with it.
        // A question still open is answered no (Later), so the update is never left waiting on a window nobody sees.
        onVisibleChanged: {
            if (visible) return;
            if (store.talk.question) store.talk.reply("no");
            if (!store.talk.live) Qt.quit();
        }
        Connections { target: store.talk; function onFinished(code) { if (!win.visible) Qt.quit(); } }
        sentenceFailed: store.mode === "failed" || store.mode === "checkFailed"
        sentence: {
            switch (store.mode) {
            case "preparing":
                return store.watch.total > 0 && store.watch.step === "upgrade"
                    ? Words.tr("{n} of {total} installed", { n: store.watch.installed, total: store.watch.total })
                    : (root.stepWords[store.watch.step] || Words.tr("Starting"));
            case "ready": return Words.tr("Ready · restart to use it");
            case "failed": return Words.tr("Did not finish");
            case "waiting": return store.checked > 0 ? Words.tr("Looked at {time}", { time: Style.formatTime(new Date(store.checked * 1000)) }) : "";   // how many is the page's own first line
            default: return root.checkTitle;
            }
        }

        FocusScope {
            anchors.fill: parent
            focus: true
            Keys.onPressed: event => {
                const ctrl = (event.modifiers & Qt.ControlModifier) !== 0;
                if (ctrl && (event.key === Qt.Key_W || event.key === Qt.Key_Q)) { win.visible = false; event.accepted = true; }
            }

            Rectangle { anchors.fill: parent; color: Theme.background }
            Flickable {
                id: page
                anchors.fill: parent
                contentHeight: body.implicitHeight + Style.stepRegion * 2
                boundsBehavior: Flickable.StopAtBounds
                Follow { view: page }
                Fades { view: page }
                clip: true

                Column {
                    id: body
                    width: Math.min(Sizes.column, page.width - Style.stepRegion * 2)
                    x: (page.width - width) / 2
                    y: Style.stepRegion
                    spacing: Style.stepRegion

                    ReadFailed {
                        visible: store.loaded && store.readFailed && store.mode !== "preparing"
                        width: parent.width
                        title: Words.tr("What the update changes could not be read")
                        onRetry: store.reload()
                    }

                    // Waiting: the count, what is in it, and the one thing to press.
                    Item {
                        visible: store.mode === "waiting"
                        width: parent.width; height: Math.max(count.implicitHeight, prepare.height)
                        Row {
                            id: count
                            spacing: Style.stepGroup
                            anchors.verticalCenter: parent.verticalCenter
                            Label {
                                id: figure
                                text: store.waiting.count
                                anchors.verticalCenter: parent.verticalCenter
                                font.pixelSize: Style.display
                                font.features: { "tnum": 1 }
                            }
                            Column {
                                anchors.verticalCenter: parent.verticalCenter
                                Label { text: Words.n(store.waiting.count, "update waiting", "updates waiting"); font.pixelSize: Style.title }
                                Label {
                                    width: Math.max(0, body.width - figure.width - prepare.width - Style.stepRegion * 2)
                                    text: root.inIt(store.waiting)
                                    font.pixelSize: Style.caption
                                    color: Theme.withAlpha(Theme.foreground, Style.textDim)
                                    wrapMode: Text.WordWrap; maximumLineCount: 5   // a longer language in a narrow window
                                    elide: Text.ElideRight
                                }
                            }
                        }
                        Act {
                            id: prepare
                            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                            primary: true
                            words: Words.tr("Prepare the update")
                            onClicked: store.prepare()
                        }
                    }
                    Label {
                        visible: store.mode === "waiting"
                        width: parent.width
                        text: store.rooms ? Words.tr("It is built beside the system you use, which is not touched until you restart. If the new one does not start, you are back on this one.")
                                          : Words.tr("This computer is not using rooms, so the update happens in place and cannot be undone.")
                        wrapMode: Text.WordWrap
                        font.pixelSize: Style.caption
                        color: Theme.withAlpha(Theme.foreground, Style.textDim)
                    }

                    // Preparing: the steps, every package, and what pacman says.
                    Column {
                        visible: store.mode === "preparing"
                        width: parent.width
                        spacing: Style.stepRegion
                        Item {
                            width: parent.width; height: making.implicitHeight
                            Label {
                                id: making
                                text: store.inPlace ? Words.tr("Updating this system") : Words.tr("Preparing a new system")
                                font.pixelSize: Style.heading
                            }
                            Label {
                                anchors { right: parent.right; baseline: making.baseline }
                                visible: (store.watch.started || 0) > 0
                                text: root.clock(root.now - (store.watch.started || root.now))
                                font.family: Style.monoFamily
                                font.pixelSize: Style.title
                                font.features: { "tnum": 1 }
                                color: Theme.withAlpha(Theme.foreground, Style.textDim)
                            }
                        }
                        StepRail {
                            width: parent.width
                            step: store.watch.step || "space"
                            end: store.watch.end || ""
                            inPlace: store.inPlace
                            since: store.watch.since || 0
                            now: root.now
                        }
                        // A question takumi update asks on the way (try again, free up space): answered here.
                        Rectangle {
                            visible: store.talk.question !== null
                            width: parent.width; height: ask.implicitHeight + Style.stepBlock * 2
                            radius: Style.slotRadius
                            color: Theme.withAlpha(Theme.waiting, 0.08)
                            border.width: Style.hairline
                            border.color: Theme.withAlpha(Theme.waiting, 0.4)
                            Column {
                                id: ask
                                x: Style.stepBlock; y: Style.stepBlock
                                width: parent.width - Style.stepBlock * 2
                                spacing: Style.stepGroup
                                Label {
                                    width: parent.width
                                    text: store.talk.question ? store.talk.question.prompt : ""
                                    wrapMode: Text.WordWrap
                                }
                                Row {
                                    spacing: Style.stepItem
                                    Act { primary: !(store.talk.question && store.talk.question.careful); words: Words.tr("Yes"); onClicked: if (store.talk.ready()) store.talk.reply("yes") }
                                    Act { words: Words.tr("No"); onClicked: store.talk.reply("no") }
                                }
                            }
                        }
                        PackageField {
                            visible: ["upgrade", "install", "stage", "migrate"].indexOf(store.watch.step) >= 0 || store.watch.total > 0
                            width: parent.width
                            total: store.watch.total || 0
                            downloaded: store.watch.downloaded || 0
                            installed: store.watch.installed || 0
                            doing: store.watch.step === "upgrade" ? (store.watch.doing || "") : ""
                            running: store.watch.step === "upgrade"
                        }
                        // pacman's own last lines, as they are.
                        Rectangle {
                            visible: (store.watch.lines || []).length > 0
                            width: parent.width; height: Sizes.logTall
                            radius: Style.slotRadius
                            color: "transparent"
                            border.width: Style.hairline
                            border.color: Theme.tint(Style.lineHair)
                            clip: true
                            Column {
                                anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: Style.stepGroup }
                                Repeater {
                                    model: store.watch.lines || []
                                    Label {
                                        required property string modelData
                                        width: parent.width
                                        text: modelData
                                        font.family: Style.monoFamily
                                        font.pixelSize: Style.micro
                                        font.features: { "liga": 0, "calt": 0 }
                                        color: Theme.withAlpha(Theme.foreground, Style.textFaint)
                                        elide: Text.ElideRight
                                    }
                                }
                            }
                        }
                    }

                    // Ready: one restart away.
                    Column {
                        visible: store.mode === "ready"
                        width: parent.width
                        spacing: Style.stepGroup
                        Label { text: Words.tr("Ready to restart"); font.pixelSize: Style.heading }
                        Label {
                            width: parent.width
                            text: Words.tr("The new system starts the next time you restart. If it does not start, you are back on this one.")
                            wrapMode: Text.WordWrap
                            color: Theme.withAlpha(Theme.foreground, Style.textDim)
                        }
                        Row {
                            spacing: Style.stepItem
                            Act { primary: true; words: Words.tr("Restart now"); onClicked: store.restart() }
                            Act { visible: store.talk.question !== null; words: Words.tr("Later"); onClicked: store.later() }
                        }
                    }

                    // Failed: why, in its own sentence, and trying again.
                    Column {
                        visible: store.mode === "failed"
                        width: parent.width
                        spacing: Style.stepGroup
                        Label { text: Words.tr("The update did not finish"); font.pixelSize: Style.heading }
                        Label {
                            width: parent.width
                            text: store.watch.why || Words.tr("Nothing changed; your system is as it was.")
                            wrapMode: Text.WordWrap
                            color: Theme.dangerText
                        }
                        Row {
                            spacing: Style.stepItem
                            Act { primary: true; words: Words.tr("Try again"); onClicked: store.prepare() }
                            // Not enough space: Free up space, the Core's conversation (takumi update clean).
                            Act {
                                visible: store.watch.why === Words.tr("There is not enough space on the disk for the update.") || /space/i.test(store.watch.why || "")
                                words: Words.tr("Free up space")
                                onClicked: Quickshell.execDetached(["qs", "-c", "takumi"].concat(["ipc", "--any-display", "call", "core", "search", "free up space"]))
                            }
                            Act { words: Words.tr("Open the log"); onClicked: store.openLog() }
                        }
                    }

                    // Checking and retrying never start an installation.
                    Item {
                        visible: store.loaded && !store.readFailed && ["current", "unlisted", "unknown", "stale", "checking", "checkFailed"].includes(store.mode)
                        width: parent.width; height: Math.max(current.implicitHeight, look.height)
                        Column {
                            id: current
                            width: Math.max(0, parent.width - look.width - Style.stepGroup)
                            anchors.verticalCenter: parent.verticalCenter
                            Label {
                                width: parent.width
                                text: root.checkTitle
                                wrapMode: Text.Wrap
                                font.pixelSize: Style.heading
                            }
                            Label {
                                width: parent.width
                                text: root.checkDetail()
                                visible: text !== ""
                                wrapMode: Text.Wrap
                                font.pixelSize: Style.caption
                                color: store.mode === "checkFailed" ? Theme.dangerText : Theme.withAlpha(Theme.foreground, Style.textDim)
                            }
                        }
                        Act {
                            id: look
                            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                            enabled: !store.talk.live
                            words: store.mode === "checkFailed" ? Words.tr("Try again") : Words.tr("Look now")
                            onClicked: store.look()
                        }
                    }

                    Rectangle { width: parent.width; height: Style.hairline; color: Theme.tint(Style.lineHair); visible: changes.visible }

                    // What changes, or what went in.
                    Column {
                        id: changes
                        readonly property var shown: store.mode === "ready" || store.mode === "current" ? store.last : store.waiting
                        visible: (shown.count || 0) > 0
                        width: parent.width
                        spacing: Style.stepBlock
                        Label {
                            text: store.mode === "ready" ? Words.tr("What is in the new system")
                                : store.mode === "current" ? (store.last.when ? Words.tr("What the last update brought, {day}", { day: Words.date(new Date(store.last.when * 1000), "d MMMM") }) : Words.tr("What the last update brought"))
                                : Words.tr("What changes")
                            font.pixelSize: Style.title
                        }
                        ChangeList { width: parent.width; changes: changes.shown }
                    }

                    // Which versions of Takumi come: not while one is being made.
                    Rectangle { width: parent.width; height: Style.hairline; color: Theme.tint(Style.lineHair); visible: which.visible }
                    WhichVersions {
                        id: which
                        visible: store.loaded && store.mode !== "preparing" && store.mode !== "failed"
                        width: parent.width + Style.stepItem * 2
                        onChanged: if (store.mode !== "ready") store.look()
                    }
                }
            }
        }
    }
}
