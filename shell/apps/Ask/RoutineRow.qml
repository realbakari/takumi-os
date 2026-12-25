// One routine on the Routines page: its name, when it runs, how its last run went and when the next is; Run now,
// Pause or Resume, Edit (its schedule, and which steps ask each time) and Delete, which asks first. A last run
// that failed says why in red; one that waits for you says so in amber, with Go on. See docs/routines.md.
import QtQuick
import Quickshell.Io
import "../Look"
import "../Parts"
import "History.js" as History

Rectangle {
    id: row
    property var routine: ({})
    property AskState store: null
    signal runIt(string id, string name, int from)
    readonly property var last: routine.last ?? null
    readonly property string result: last ? last.result : ""
    property bool editing: false
    property string draft: routine.schedule ?? "on demand"
    readonly property bool unsaved: draft !== (routine.schedule ?? "on demand")   // then its button says Cancel, for that is what it does

    width: parent ? parent.width : 0
    implicitHeight: body.implicitHeight + Style.stepBlock * 2
    height: implicitHeight
    radius: Style.fieldRadius
    color: Theme.withAlpha(Theme.surface, 1)
    border.width: Style.hairline
    border.color: Theme.tint(Style.lineHair)
    Accessible.role: Accessible.Grouping
    Accessible.name: (routine.name ?? "") + ", " + whenWords.text

    function stamp(s) {
        const d = History.local(s);
        if (!d) return "";
        const day = History.day(d, new Date()), time = Style.formatTime(d);
        return day === "Today" ? Words.tr("today at {time}", { time: time })
            : day === "Tomorrow" ? Words.tr("tomorrow at {time}", { time: time })
            : day === "Yesterday" ? Words.tr("yesterday at {time}", { time: time })
            : Words.tr("{day} at {time}", { day: Words.date(d, "ddd d MMM"), time: time });
    }
    function act(argv) { doer.command = argv; doer.running = true; }

    // Waits on you: the amber line, as a step that waits has it.
    Rectangle {
        visible: row.result === "waiting"
        x: 0; y: row.radius
        width: AskStyle.rail; height: row.height - row.radius * 2
        color: Theme.waiting
    }

    Column {
        id: body
        x: Style.stepBlock; y: Style.stepBlock
        width: row.width - Style.stepBlock * 2
        spacing: Style.stepSnug

        Label {
            width: parent.width
            text: row.routine.name ?? ""
            font.pixelSize: Style.title
            font.weight: Font.DemiBold
        }
        Label {
            id: whenWords
            width: parent.width
            text: (row.routine.paused ? Words.tr("Paused") + " · " : "") + (row.routine.when ?? Words.tr("On demand"))
                + " · " + Words.n((row.routine.steps ?? []).length, "{n} step", "{n} steps")
                + (row.routine.next && !row.routine.paused ? " · " + Words.tr("next {when}", { when: row.stamp(row.routine.next) }) : "")
            dim: Style.textDim
            wrapMode: Text.WordWrap
            elide: Text.ElideNone
        }
        Label {
            width: parent.width
            text: !row.last ? Words.tr("Not run yet")
                : Words.tr("Last run {when}: {result}", { when: row.stamp(row.last.at), result: row.last.said || row.last.result })
            color: row.result === "failed" ? Theme.dangerText : row.result === "waiting" ? Theme.waitingText : Theme.withAlpha(Theme.foreground, Style.textMicro)
            font.pixelSize: Style.caption
            wrapMode: Text.WordWrap
            elide: Text.ElideNone
            maximumLineCount: 3
        }

        // Asked to delete: the question, in place, and its two answers.
        Item {
            width: parent.width
            height: visible ? AskStyle.button : 0
            visible: remover.question !== null
            Label {
                anchors { left: parent.left; right: answers.left; rightMargin: Style.stepGroup; verticalCenter: parent.verticalCenter }
                text: remover.question ? remover.question.prompt : ""
                color: Theme.waitingText
                wrapMode: Text.WordWrap
                elide: Text.ElideNone
            }
            Row {
                id: answers
                anchors.right: parent.right
                spacing: Style.stepSnug
                AskButton { text: Words.tr("Keep it"); onClicked: remover.reply("no") }
                AskButton { text: Words.tr("Delete"); danger: true; onClicked: remover.reply("yes") }
            }
        }

        // Flow, not Row: in a longer language the buttons go on to a second line rather than past the card.
        Flow {
            width: parent.width
            spacing: Style.stepSnug
            visible: remover.question === null
            AskButton {
                visible: row.result === "waiting"
                text: Words.tr("Go on from step {n}", { n: row.last ? row.last.step || 1 : 1 })
                primary: true
                onClicked: row.runIt(row.routine.id, row.routine.name, row.last.step || 1)
            }
            AskButton { text: Words.tr("Run now"); icon: "play"; onClicked: row.runIt(row.routine.id, row.routine.name, 1) }
            AskButton {
                visible: (row.routine.schedule ?? "on demand") !== "on demand"
                text: row.routine.paused ? Words.tr("Resume") : Words.tr("Pause")
                icon: row.routine.paused ? "play" : "pause"
                enabled: !doer.running
                onClicked: row.act(["takumi", "routine", row.routine.paused ? "resume" : "pause", row.routine.id])
            }
            AskButton {
                text: !row.editing ? Words.tr("Edit") : row.unsaved ? Words.tr("Cancel") : Words.tr("Done")
                icon: !row.editing ? "edit" : row.unsaved ? "" : "check"
                onClicked: { row.editing = !row.editing; row.draft = row.routine.schedule ?? "on demand"; }
            }
            AskButton {
                text: Words.tr("Delete")
                enabled: !remover.live
                onClicked: remover.start(["takumi", "routine", "remove", row.routine.id], { kind: "remove" })
            }
        }
        Label {
            width: parent.width
            visible: text !== ""
            text: doer.problem !== "" ? doer.problem : (remover.ended && remover.code !== 0 ? remover.said : "")
            color: Theme.dangerText
            font.pixelSize: Style.caption
            wrapMode: Text.WordWrap
            elide: Text.ElideNone
        }

        // Edit: when it runs, and which steps ask each time. A section that opens in place.
        Column {
            width: parent.width
            visible: row.editing
            spacing: Style.stepGroup
            topPadding: Style.stepItem
            opacity: row.editing ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Style.calmFade } }

            Label { text: Words.tr("Runs"); micro: true }
            SchedulePicker { width: parent.width; value: row.draft; onPicked: v => row.draft = v }
            Row {
                width: parent.width
                spacing: Style.stepSnug
                AskButton {
                    id: saveSchedule
                    text: Words.tr("Save schedule")
                    primary: true
                    enabled: row.draft !== (row.routine.schedule ?? "") && !doer.running
                    onClicked: row.act(["takumi", "routine", "schedule", row.routine.id, row.draft])
                }
                Label {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - saveSchedule.width - parent.spacing
                    visible: row.draft === (row.routine.schedule ?? "")
                    text: Words.tr("Choose another time to save it")
                    font.pixelSize: Style.caption
                    dim: Style.textFaint
                    wrapMode: Text.WordWrap
                    elide: Text.ElideNone
                }
            }

            Label { text: Words.tr("Steps"); micro: true }
            Repeater {
                model: row.routine.steps ?? []
                delegate: Column {
                    id: stepItem
                    required property var modelData
                    required property int index
                    width: parent.width
                    spacing: Style.stepHair
                    Item {
                        width: parent.width
                        height: Math.max(stepWords.implicitHeight, removeStep.height)
                        Column {
                            id: stepWords
                            anchors { left: parent.left; right: removeStep.left; rightMargin: Style.stepGroup }
                            Label {
                                width: parent.width
                                text: (stepItem.index + 1) + ". " + (stepItem.modelData.words || stepItem.modelData.run)
                                color: stepItem.modelData.broken ? Theme.dangerText : Theme.foreground
                                wrapMode: Text.WordWrap
                                elide: Text.ElideNone
                            }
                            Label {
                                width: parent.width
                                text: stepItem.modelData.broken ? Words.tr("{command}: not a command Takumi can run any more", { command: stepItem.modelData.run }) : stepItem.modelData.run
                                font.family: Style.monoFamily
                                font.pixelSize: Style.caption
                                dim: Style.textMicro
                                wrapMode: Text.WrapAnywhere
                                elide: Text.ElideNone
                            }
                        }
                        AskButton {
                            id: removeStep
                            anchors.right: parent.right
                            visible: (row.routine.steps ?? []).length > 1
                            text: Words.tr("Remove")
                            enabled: !doer.running
                            onClicked: row.act(["takumi", "routine", "step", row.routine.id, String(stepItem.index + 1), "remove"])
                        }
                    }
                    CheckRow {
                        width: parent.width
                        locked: stepItem.modelData.locked
                        checked: stepItem.modelData.ask
                        text: Words.tr("Ask before it runs, every time")
                        detail: stepItem.modelData.locked ? Words.tr("It changes the system, so it always asks.") : ""
                        onToggled: row.act(["takumi", "routine", "step", row.routine.id, String(stepItem.index + 1), stepItem.modelData.ask ? "auto" : "ask"])
                    }
                }
            }
        }
    }

    // Pause, resume, schedule and step changes: short commands; the list is read again after each.
    Process {
        id: doer
        property string problem: ""
        property string last: ""
        onRunningChanged: if (running) { problem = ""; last = ""; }
        stdout: SplitParser { onRead: line => { if (line.trim()) doer.last = line.trim(); } }
        stderr: SplitParser { onRead: line => { if (line.trim()) doer.last = line.trim(); } }
        onExited: (exitCode, exitStatus) => {
            if (exitCode !== 0) doer.problem = doer.last || Words.tr("That did not work.");
            if (row.store) row.store.readRoutines();
        }
    }
    // Delete asks first: the command's own question, answered here.
    Talk {
        id: remover
        steps: false
        onFinished: code => { if (row.store) row.store.readRoutines(); }
    }
}
