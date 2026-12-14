// One conversation: what was asked (or which routine ran), its steps and how it ended. The one going on
// now reads the live conversation (Talk.qml); the others are read back from Intent's transcript (History.js).
// After one that did something, "Keep as a routine" opens the sheet that keeps its steps. See docs/routines.md.
import QtQuick
import "../Look"
import "../Parts"
import "History.js" as History

Column {
    id: view
    property var run: ({})               // History.js's conversation, or for the live one the same shape from Talk
    property Talk talk: null             // the live conversation, when this is it
    property AskState store: null
    property bool fromHere: true         // started in this window, not in the Core
    property bool canRecall: false
    signal recall(string request)
    signal inspecting()
    signal approve()
    signal skip()
    signal goOn(string routine, int step)
    signal openRoutines()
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

    // What was asked, or the routine that ran, and when.
    Item {
        width: view.width
        id: heading
        height: bubble.height + (kind.visible ? Style.stepTight + kind.height : 0) + Style.stepSnug
        Rectangle {
            id: bubble
            anchors.right: parent.right
            width: Math.min(Math.ceil(request.implicitWidth) + Style.stepBlock * 2,
                            heading.width - Math.min(Style.stepRegionWide * 3, heading.width * 0.12))
            height: request.text ? request.implicitHeight + Style.stepGroup * 2 : 0
            radius: Style.tileRadius
            color: Theme.accentTint(Style.fillSelected)
            Label {
                id: request
                x: Style.stepBlock
                y: Style.stepGroup
                width: Math.max(1, parent.width - x * 2)
                text: view.isRoutine ? (view.run.routine || view.run.request || "") : (view.run.request ?? "")
                font.pixelSize: Style.subtitle
                lineHeight: 1.14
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
            dim: Style.textMicro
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
                        : Qt.formatDate(at, "ddd d MMM") + " " + time);
                }
                return parts.join(" · ");
            }
        }
    }

    // The steps.
    Repeater {
        model: view.liveView ? view.talk.cardModel : (view.run.steps ?? [])
        delegate: StepCard {
            required property var modelData
            required property int index
            readonly property var s: view.liveView ? JSON.parse(modelData.json ?? "{}") : modelData
            width: view.width
            step: s
            arriving: view.liveView
            words: s.summary || (view.store && view.store.manifest ? view.store.words(s.line ?? "") : "")
            answerable: view.live && s.state === "waiting" && view.talk.waitingCard?.n === s.n
            onDisclosureChanged: view.inspecting()
            onApprove: view.approve()
            onSkip: view.skip()
        }
    }

    // While it works with no step running: what it is doing now, beside the one ring that turns.
    Row {
        visible: view.live && view.talk.question === null && !view.talk.cards.some(c => c.state === "running")
        spacing: Style.stepItem
        height: Math.max(AskStyle.slot, progressWords.implicitHeight)
        Item { width: AskStyle.slot; height: AskStyle.slot; Ring { anchors.centerIn: parent } }
        Label {
            anchors.verticalCenter: parent.verticalCenter
            id: progressWords
            width: view.width - AskStyle.slot - Style.stepItem
            wrapMode: Text.Wrap
            elide: Text.ElideNone
            text: view.talk ? (view.talk.note || Words.tr("Thinking…")) : ""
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
    Flow {
        width: view.width
        spacing: Style.stepItem
        visible: !view.live && !view.keeping
        AppAction {
            flat: true
            visible: response.text !== ""
            height: AskStyle.button
            width: Math.max(copyText.implicitWidth, copiedText.implicitWidth) + Style.stepGroup * 2
            accessibleName: copied.running ? copiedText.text : copyText.text
            onClicked: {
                clipboard.text = response.plain;
                clipboard.selectAll();
                clipboard.copy();
                clipboard.text = "";
                copied.restart();
            }
            Timer { id: copied; interval: Style.sweep }
            Label {
                id: copyText
                visible: !copied.running
                anchors.centerIn: parent
                text: Words.tr("Copy")
                dim: Style.textDim
            }
            Label {
                id: copiedText
                visible: copied.running
                anchors.centerIn: parent
                text: Words.tr("Copied")
                dim: Style.textDim
            }
        }
        AskButton {
            visible: !view.isRoutine && !!view.run.request
            enabled: view.canRecall
            flat: true
            icon: "edit"
            text: Words.tr("Edit request")
            onClicked: view.recall(view.run.request)
        }
        AskButton {
            visible: !view.isRoutine && view.run.id !== undefined && (view.run.kept ?? []).length > 0 && view.keptWords === ""
            flat: true
            text: Words.tr("Keep as a routine")
            icon: "history"
            onClicked: { view.inspecting(); view.keeping = true; Qt.callLater(() => sheet.reset()); }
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
