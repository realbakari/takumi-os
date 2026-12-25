// One conversation: what was asked (or which routine ran), its steps and how it ended. The one going on
// now reads the live conversation (Talk.qml); the others are read back from Intent's transcript (History.js).
// After one that did something, "Keep as a routine" opens the sheet that keeps its steps. See docs/routines.md.
import QtQuick
import Quickshell.Io
import "../Look"
import "../Parts"
import "History.js" as History
import "SystemReading.js" as SystemReading
import "../Look/Undo.js" as Undo

Column {
    id: view
    property var run: ({})               // History.js's conversation, or for the live one the same shape from Talk
    property Talk talk: null             // the live conversation, when this is it
    property AskState store: null
    property bool fromHere: true         // started in this window, not in the Core
    property bool canRecall: false
    signal recall(string request)
    signal inspecting()
    signal opened(Item item)              // something opened in place that should be in sight (the keep sheet)
    signal approve()
    readonly property alias answer: response
    signal skip()
    signal goOn(string routine, int step)
    signal openRoutines()
    signal act(var argv, string words)      // a reading's verb, pressed: it runs here, as a conversation
    readonly property bool live: talk !== null && talk.live
    readonly property bool liveView: talk !== null
    readonly property bool isRoutine: (run.kind ?? "") === "routine"
    readonly property bool waits: !liveView && (run.steps ?? []).some(x => x.state === "waiting")
    // The routine's own step it waits at, from its last run, while that last run is still this wait.
    readonly property int waitingAt: {
        if (!isRoutine || !store || !(run.steps ?? []).some(x => x.state === "waiting")) return 0;
        const r = store.routines.find(x => x.name === run.routine);
        return r && r.last && r.last.result === "waiting" ? (r.last.step || 1) : 0;
    }
    property bool keeping: false
    property string keptWords: ""
    spacing: Style.stepItem
    // What a finished conversation shows: the lookups fold into one line (WorkFold), and what changed something,
    // failed, was skipped or waits stays on its own. While it runs, every step shows as it goes.
    readonly property var allSteps: liveView ? talk.cards : (run.steps ?? [])
    readonly property bool finished: !live
    function riskOf(s) { return s.risk !== undefined ? s.risk : (store ? store.risk(s.line ?? "") : 1); }
    // A lookup: a step that only read. One that was approved, or that declared its way back, changed something.
    function isLook(s) { return s.state === "done" && !s.approved && !s.undo && riskOf(s) === 0; }
    readonly property var looks: finished ? allSteps.filter(s => isLook(s)) : []
    // The health or the system it looked at, drawn as readings under the answer (Reading.qml), once each.
    readonly property var readings: finished && !isRoutine
        ? allSteps.filter(s => s.state === "done" && (String(s.line ?? "").startsWith("takumi health") || SystemReading.command(s.line) !== null))
            .map(s => s.line).filter((l, i, a) => a.indexOf(l) === i) : []
    readonly property var kept: finished ? allSteps.filter(s => !isLook(s)) : []
    // The record of what it changed, read back from the transcript (History.js): for the live one once it is written.
    readonly property var record: liveView ? (store ? store.run(talk.runId) : null) : run
    readonly property int changed: record && record.changes ? record.changes.length : 0
    readonly property int leftToUndo: record ? (record.left ?? 0) : 0
    readonly property int never: record && record.changes ? record.changes.filter(x => x.undo === "never").length : 0
    readonly property int byHand: record && record.changes ? record.changes.filter(x => !x.undone && Undo.noted(x.undo, x.stays) === "hand").length : 0
    // Before Undo is pressed: what will not come back, what is yours to do, what is gone, each with the change it is about
    // when there are several.
    readonly property string aside: record && record.changes ? record.changes.filter(x => !x.undone && x.stays)
        .map(x => (record.changes.length > 1 && (x.title || x.summary) ? Undo.brief(Words.tr(x.title || x.summary)) + " · " : "")
            + Undo.sentence(Undo.noted(x.undo, x.stays), x.stays, Words.tr)).filter((s, i, a) => a.indexOf(s) === i).join("\n") : ""
    // The conversation's own actions (Copy, Edit request, Keep, Undo) show under the pointer or with the keys, as
    // the time beside what was asked does: at rest the conversation is its words.
    HoverHandler { id: hover }
    readonly property bool reveal: hover.hovered || copyButton.activeFocus || editButton.activeFocus || keepButton.activeFocus || undoButton.activeFocus

    // What was asked, or the routine that ran, and when.
    Item {
        width: view.width
        id: heading
        height: bubble.height + (kind.visible ? Style.stepTight + kind.height : 0) + Style.stepSnug
        Rectangle {
            id: bubble
            anchors.right: parent.right
            width: Math.min(Math.ceil(request.implicitWidth) + Style.stepGroup * 2, Math.round(heading.width * 0.8))
            height: request.text ? request.implicitHeight + Style.stepItem * 2 + Style.stepHair : 0
            radius: Style.fieldRadius
            color: Theme.tint(Style.fillField)
            Label {
                id: request
                x: Style.stepGroup
                y: Style.stepItem + Style.stepHair / 2
                width: Math.max(1, parent.width - x * 2)
                text: view.isRoutine ? (view.run.routine || view.run.request || "") : (view.run.request ?? "")
                font.pixelSize: Style.body
                lineHeight: 1.3
                wrapMode: Text.Wrap
                elide: Text.ElideNone
            }
        }
        Label {
            id: kind
            visible: text !== ""
            anchors { right: parent.right; rightMargin: Style.stepSnug; top: bubble.bottom; topMargin: Style.stepTight }
            width: parent.width - Style.stepSnug
            horizontalAlignment: Text.AlignRight
            wrapMode: Text.Wrap
            elide: Text.ElideNone
            font.pixelSize: Style.caption
            font.weight: Font.Normal
            font.features: { "tnum": 1 }
            dim: Style.textMicro
            opacity: view.reveal ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Style.calmFade; easing.type: Easing.OutCubic } }
            text: {
                const parts = [];
                if (view.isRoutine) parts.push(Words.tr("Routine"));
                else if (!view.fromHere) parts.push(Words.tr("From the Core"));
                const at = view.run.at ? new Date(view.run.at) : null;
                if (at && !isNaN(at)) {
                    const d = History.day(at, new Date()), time = Style.formatTime(at);
                    parts.push(d === "Today" ? time
                        : d === "Yesterday" ? Words.tr("Yesterday {time}", { time: time })
                        : d === "Tomorrow" ? Words.tr("Tomorrow {time}", { time: time })
                        : Words.date(at, "ddd d MMM") + " " + time);
                }
                return parts.join(" · ");
            }
        }
    }

    // Why it proposes what it proposes, in the assistant's words: above the cards, before and after you decide.
    Label {
        width: view.width
        visible: text !== ""
        text: (view.live || view.liveView ? view.talk.why : "") || (view.run.why ?? "")
        wrapMode: Text.Wrap
        elide: Text.ElideNone
        lineHeight: 1.3
    }

    // The steps: while it runs, each as it goes; once it ended, the lookups folded and the rest on their own.
    WorkFold {
        width: view.width
        steps: view.looks
        startedAt: view.run.at ? Date.parse(view.run.at) / 1000 : 0
        endedAt: view.allSteps.reduce((m, s) => Math.max(m, Number(s.at || 0)), 0)
        store: view.store
        onDisclosureChanged: view.inspecting()
    }
    Repeater {
        model: view.live ? view.talk.cardModel : view.kept
        delegate: StepCard {
            required property var modelData
            required property int index
            readonly property var s: modelData.json !== undefined ? JSON.parse(modelData.json || "{}") : modelData
            width: view.width
            step: s
            arriving: view.live
            words: s.summary || (view.store && view.store.manifest ? view.store.words(s.line ?? "") : "")
            answerable: view.live && s.state === "waiting" && view.talk.waitingCard?.n === s.n
            store: view.store
            onDisclosureChanged: view.inspecting()
            onApprove: view.approve()
            onSkip: view.skip()
        }
    }

    // While it works: what it is doing now, how far it is and for how long. The one ring that turns is here, or on the card that runs.
    Row {
        id: working
        visible: view.live && view.talk.question === null
        readonly property bool onCard: view.live && view.talk.cards.some(c => c.state === "running")
        spacing: Style.stepItem
        // How long it has worked, for the words beside the ring: from when it was asked, a second at a time.
        property int seconds: 0
        Timer {
            interval: 1000; repeat: true; triggeredOnStart: true
            running: working.visible
            onTriggered: { const at = view.run.at ? Date.parse(view.run.at) : 0; working.seconds = at ? Math.max(0, Math.round((Date.now() - at) / 1000)) : 0; }
        }
        height: Math.max(AskStyle.slot, progressWords.implicitHeight)
        Item { width: AskStyle.slot; height: AskStyle.slot; Ring { visible: !working.onCard; anchors.centerIn: parent } }
        Label {
            anchors.verticalCenter: parent.verticalCenter
            id: progressWords
            width: view.width - AskStyle.slot - Style.stepItem
            wrapMode: Text.Wrap
            elide: Text.ElideNone
            text: view.talk ? (view.talk.note || (working.onCard ? Words.tr("Working…") : Words.tr("Thinking…"))) + (view.talk.progress >= 0 ? " · " + Words.percent(Math.round(view.talk.progress * 100)) : "") + (working.seconds >= 2 ? " · " + Words.tr("{n} s", { n: working.seconds }) : "") : ""
            font.features: { "tnum": 1 }
            dim: Style.textDim
        }
    }

    // How it ended: the answer in full ink, each paragraph with the steps it rests on under it (Answer.qml); a
    // failure in red; a routine that waits for you in amber.
    Answer {
        id: response
        width: view.width
        visible: text !== ""
        topPadding: Style.stepTight
        text: view.liveView ? (view.talk.ended ? view.talk.said : "") : (view.run.said || view.run.stopped || "")
        readonly property bool failed: view.liveView ? (view.talk.ended && view.talk.code !== 0 && !view.talk.declined && !view.talk.stopped)
            : (!view.run.said && !!view.run.stopped && !view.waits)
        ink: failed ? Theme.dangerText : view.waits ? Theme.waiting : Theme.foreground
        steps: view.liveView ? view.talk.cards : (view.run.steps ?? [])
        store: view.store
    }

    Repeater {
        model: view.readings
        delegate: Reading {
            required property string modelData
            width: view.width
            line: modelData
            onActed: (argv, words) => view.act(argv, words)
        }
    }

    // What it changed, and the way back (takumi intent undo, lib/undo.sh): "Changed 2 things" with Undo while any
    // of it can be put back; once it is, "put back"; a change that cannot be taken back (a text sent) says so.
    Row {
        id: changes
        visible: view.finished && view.changed > 0 && !view.isRoutine
        spacing: Style.stepSnug
        height: Math.max(AskStyle.button, changeWords.implicitHeight, undoSaid.height)
        property string said: ""
        property bool failed: false
        Icon {
            anchors.verticalCenter: parent.verticalCenter
            name: "history"; size: Style.iconSmall
            color: Theme.withAlpha(Theme.foreground, Style.textDim)
            // The software renderer draws a Shape scrolled out of the list over what is outside it: hide it there.
            opacity: GraphicsInfo.api !== GraphicsInfo.Software || Style.insideViewport(this) ? 1 : 0
        }
        Label {
            id: changeWords
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(implicitWidth, view.width - Style.iconSmall - (undoButton.visible ? undoButton.width : 0) - Style.stepRegion)
            text: (view.changed === 1 ? Words.tr("Changed one thing") : Words.tr("Changed {n} things", { n: view.changed }))
                // Once Undo here has said what it put back, that says it: once is enough.
                + (view.leftToUndo === 0 && view.changed > view.never + view.byHand && changes.said === "" ? " · " + Words.tr("put back") : "")
                + (view.never === 0 ? "" : view.never === view.changed ? " · " + Words.tr("cannot be taken back")
                   : " · " + Words.tr("{n} cannot be taken back", { n: view.never }))
                + (view.byHand === 0 || view.aside !== "" ? "" : " · " + Words.tr("undo cannot put it back"))
            font.pixelSize: Style.body
            dim: Style.textDim
            elide: Text.ElideRight
        }
        AskButton {
            id: undoButton
            anchors.verticalCenter: parent.verticalCenter
            visible: view.leftToUndo > 0 && !undoing.running
            text: Words.tr("Undo")
            onClicked: { changes.said = ""; changes.failed = false; undoing.running = true; }
        }
        // What Undo said wraps in what is left of the line: the name of what was put back is the point.
        Label {
            id: undoSaid
            anchors.verticalCenter: parent.verticalCenter
            visible: text !== ""
            width: Math.min(implicitWidth, Math.max(Style.space(80), view.width - Style.iconSmall - changeWords.width
                                                    - (undoButton.visible ? undoButton.width : 0) - changes.spacing * 3))
            wrapMode: Text.Wrap
            text: undoing.running ? Words.tr("Putting it back…") : changes.said
            font.pixelSize: Style.caption
            color: changes.failed ? Theme.dangerText : Theme.withAlpha(Theme.foreground, Style.textDim)
        }
        Process {
            id: undoing
            command: ["takumi", "intent", "undo", "--json", view.record ? String(view.record.id ?? "") : ""]
            stdout: StdioCollector { id: undoOut }
            stderr: StdioCollector { id: undoErr }
            onExited: code => {
                const last = t => String(t ?? "").trim().split("\n").filter(x => x.trim() !== "").pop() ?? "";
                changes.failed = code !== 0;
                if (code === 0) { try { changes.said = JSON.parse(last(undoOut.text)).words ?? ""; } catch (e) { changes.said = last(undoOut.text); } }
                else changes.said = last(undoErr.text) || Words.tr("That did not work");
                if (view.store) view.store.readTranscript();
            }
        }
    }

    Label {
        visible: changes.visible && view.aside !== ""
        x: Style.iconSmall + Style.stepSnug
        width: view.width - x
        text: view.aside
        font.pixelSize: Style.caption
        dim: Style.textDim
        wrapMode: Text.Wrap
        elide: Text.ElideNone
    }

    // Keep clipboard operations local to Qt. Only the visible answer is copied,
    // never the step output or the command being reviewed.
    TextEdit {
        id: clipboard
        visible: false
        readOnly: true
        textFormat: TextEdit.PlainText
        Accessible.ignored: true
    }

    // What to do next with it. A Flow, so longer words go on to a second line rather than past the window.
    // It reaches past the conversation's edge by a quiet button's inset, so the first words sit on the answer's edge.
    Flow {
        x: -Style.space(12)
        width: view.width + Style.space(12)
        spacing: Style.stepTight
        visible: !view.live && !view.keeping
        opacity: view.reveal || view.waitingAt > 0 || view.keptWords !== "" ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Style.calmFade; easing.type: Easing.OutCubic } }
        AskButton {
            id: editButton
            visible: !view.isRoutine && !!view.run.request
            enabled: view.canRecall
            flat: true
            icon: "edit"
            text: Words.tr("Edit request")
            onClicked: view.recall(view.run.request)
        }
        AskButton {
            id: keepButton
            visible: !view.isRoutine && view.run.id !== undefined && (view.run.kept ?? []).length > 0 && view.keptWords === ""
            flat: true
            text: Words.tr("Keep as a routine")
            icon: "clock"
            onClicked: { view.inspecting(); view.keeping = true; Qt.callLater(() => { sheet.reset(); view.opened(keepBox); }); }
        }
        // Copy last, so Copied, a word longer, moves nothing after it.
        AskButton {
            id: copyButton
            flat: true
            visible: response.text !== ""
            icon: "doc"
            text: copied.running ? Words.tr("Copied") : Words.tr("Copy")
            onClicked: {
                clipboard.text = response.plain;
                clipboard.selectAll();
                clipboard.copy();
                clipboard.text = "";
                copied.restart();
            }
            Timer { id: copied; interval: Style.sweep }
        }
        AskButton {
            visible: view.waitingAt > 0
            text: Words.tr("Go on from step {n}", { n: view.waitingAt })
            primary: true
            onClicked: view.goOn(view.run.routine, view.waitingAt)
        }
        Label {
            visible: view.keptWords !== ""
            width: Math.min(implicitWidth, view.width)
            height: Math.max(AskStyle.button, implicitHeight)
            text: view.keptWords
            dim: Style.textDim
            wrapMode: Text.Wrap
            elide: Text.ElideNone
        }
        AskButton { visible: view.keptWords !== ""; text: Words.tr("See routines"); onClicked: view.openRoutines() }
    }

    // Keep as a routine, in place under the conversation it keeps.
    Rectangle {
        id: keepBox
        width: view.width
        height: view.keeping ? sheet.implicitHeight + Style.stepBlock * 2 : 0
        visible: view.keeping
        radius: Style.fieldRadius
        color: Theme.withAlpha(Theme.surface, 1)
        border.width: Style.hairline
        border.color: Theme.tint(Style.lineHair)
        opacity: view.keeping ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Style.calmFade } }
        KeepSheet {
            id: sheet
            x: Style.stepBlock; y: Style.stepBlock
            width: parent.width - Style.stepBlock * 2
            run: view.run
            store: view.store
            onKept: words => { view.keeping = false; view.keptWords = words; }
            onCancelled: view.keeping = false
        }
    }
}
