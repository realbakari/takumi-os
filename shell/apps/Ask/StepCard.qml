// One step Intent proposed, or a routine holds: what it does in plain words, the exact takumi line under it,
// its risk, and how it went. A step that waits on you has the amber line at its left and two buttons, Approve
// and Skip; a big change (risk 2) is approved only by a press or Shift+Enter, never by Enter alone. What it
// printed comes in under it when it is done. Red is only for a step that did not work. See docs/routines.md.
import QtQuick
import "../Look"
import "../Parts"

Rectangle {
    id: card
    property var step: ({})
    property string words: ""
    property bool answerable: false     // its question is the one open now: Approve and Skip work
    signal approve()
    signal skip()
    readonly property string st: step.state ?? ""
    readonly property int risk: step.risk ?? 0
    readonly property bool waiting: st === "waiting"
    readonly property bool failed: st === "failed"
    readonly property string out: String(step.out ?? "").split("\n").filter(l => l.trim() !== "").slice(-AskStyle.outLines).join("\n")

    width: parent ? parent.width : 0
    implicitHeight: body.implicitHeight + Style.stepGroup * 2
    height: implicitHeight
    radius: Style.fieldRadius
    color: Theme.withAlpha(Theme.surface, 1)
    border.width: Style.hairline
    border.color: waiting ? Theme.withAlpha(Theme.waiting, Style.rimLit) : Theme.tint(Style.lineHair)
    Accessible.role: Accessible.Grouping
    Accessible.name: (words || step.line || "") + ". " + stateWords.text

    // A step arrives as it is proposed: it fades in where it will stay and, with motion, rises a few points. Steps
    // read back from the transcript are simply there.
    property bool arriving: false
    opacity: arriving ? 0 : 1
    transform: Translate { id: rise; y: card.arriving && !Style.reduceMotion ? Style.stepSnug : 0 }
    Component.onCompleted: if (arriving) arrive.start()
    ParallelAnimation {
        id: arrive
        NumberAnimation { target: card; property: "opacity"; to: 1; duration: Style.calmFade; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.easeEnter }
        NumberAnimation { target: rise; property: "y"; to: 0; duration: Style.enter; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.easeEnter }
    }

    // Waits on you: one amber line, the length of the card's straight edge.
    Rectangle {
        visible: card.waiting
        x: 0; y: card.radius
        width: AskStyle.rail; height: card.height - card.radius * 2
        color: Theme.waiting
    }

    Column {
        id: body
        x: Style.stepGroup; y: Style.stepGroup
        width: card.width - Style.stepGroup * 2
        spacing: Style.stepItem

        Item {
            width: parent.width
            id: detail
            readonly property bool stacked: width < AskStyle.column * 0.75
            height: Math.max(AskStyle.slot, stepText.implicitHeight + stepText.y, stateWords.y + stateWords.height)
            // The state, at the left: a ring while it runs, a check when done, a cross in red when it failed.
            Item {
                id: slot
                width: AskStyle.slot; height: AskStyle.slot
                Ring { anchors.centerIn: parent; visible: card.st === "running" }
                Icon {
                    anchors.centerIn: parent
                    visible: card.st !== "running" && card.st !== "skipped"
                    name: card.st === "done" ? "check" : card.failed ? "cross" : card.waiting ? "bell" : "clock"
                    size: Style.icon
                    color: card.failed ? Theme.danger : card.waiting ? Theme.waiting
                        : card.st === "done" ? Theme.foreground : Theme.withAlpha(Theme.foreground, Style.textFaint)
                }
                Rectangle {
                    anchors.centerIn: parent
                    visible: card.st === "skipped"
                    width: Style.threadNode; height: width; radius: width / 2
                    color: "transparent"
                    border.width: Style.hairline
                    border.color: Theme.tint(Style.textFaint)
                }
            }
            Column {
                id: stepText
                x: AskStyle.slot + Style.stepItem
                y: detail.stacked ? stateWords.height + Style.stepTight : Math.max(0, (AskStyle.slot - implicitHeight) / 2)
                width: parent.width - x - (detail.stacked ? 0 : stateWords.width + Style.stepGroup)
                spacing: Style.stepHair
                Label {
                    width: parent.width
                    text: card.words || card.step.line || ""
                    font.pixelSize: Style.subtitle
                    opacity: card.st === "skipped" ? Style.textFaint : 1
                    wrapMode: Text.Wrap
                    elide: Text.ElideNone
                }
                Label {
                    width: parent.width
                    visible: !!card.step.line && card.words !== ""
                    text: card.step.line ?? ""
                    font.family: Style.monoFamily
                    font.pixelSize: Style.caption
                    dim: Style.textDim
                    wrapMode: Text.WrapAnywhere
                    elide: Text.ElideNone
                }
            }
            Label {
                id: stateWords
                x: detail.stacked ? stepText.x : parent.width - width
                y: detail.stacked ? 0 : Math.max(0, (AskStyle.slot - height) / 2)
                TextMetrics { id: statusMetrics; font: stateWords.font; text: stateWords.text }
                width: detail.stacked ? parent.width - stepText.x : Math.min(Math.ceil(statusMetrics.advanceWidth), parent.width * 0.4)
                wrapMode: Text.Wrap
                elide: Text.ElideNone
                micro: true
                text: card.waiting ? Words.tr("Waits for you")
                    : card.failed ? Words.tr("Did not work")
                    : card.st === "interrupted" ? Words.tr("Interrupted")
                    : card.st === "skipped" ? Words.tr("Skipped")
                    : card.st === "queued" ? (card.risk > 0 ? Words.tr("Asks before it runs") : Words.tr("Next"))
                    : card.st === "approved" ? Words.tr("Approved")
                    : card.st === "running" ? Words.tr("Running")
                    : card.risk === 2 ? Words.tr("Big change") : card.risk === 1 ? Words.tr("Asked first") : Words.tr("Ran at once")
                color: card.waiting ? (Theme.mode === "light" ? Theme.foreground : Theme.waiting) : card.failed ? Theme.danger : Theme.withAlpha(Theme.foreground, Style.textMicro)
            }
        }

        // What it printed, the last lines of it, as it was.
        Label {
            x: AskStyle.slot + Style.stepItem
            width: parent.width - x
            visible: card.out !== "" && (card.st === "done" || card.failed)
            text: card.out
            font.family: Style.monoFamily
            font.pixelSize: Style.caption
            dim: Style.textDim
            wrapMode: Text.WrapAnywhere
            elide: Text.ElideNone
            verticalAlignment: Text.AlignTop
        }

        // Approve or skip, when this is the question open now.
        Item {
            width: parent.width
            id: decision
            readonly property bool stacked: width < buttons.width + AskStyle.column * 0.5
            height: stacked ? howWords.height + Style.stepItem + buttons.height : Math.max(buttons.height, howWords.height)
            visible: card.waiting && card.answerable
            Label {
                id: howWords
                x: decision.stacked ? 0 : AskStyle.slot + Style.stepItem
                y: decision.stacked ? 0 : (parent.height - height) / 2
                width: parent.width - x - (decision.stacked ? 0 : buttons.width + Style.stepGroup)
                text: card.risk >= 2 ? Words.tr("A big change: Approve with a press, or Shift+Enter") : card.risk === 1 ? Words.tr("Changes the system; it may ask for your password") : Words.tr("Enter approves, Esc skips")
                font.pixelSize: Style.caption
                dim: Style.textMicro
                wrapMode: Text.Wrap
                elide: Text.ElideNone
            }
            Row {
                id: buttons
                anchors.right: parent.right
                y: decision.stacked ? howWords.height + Style.stepItem : (parent.height - height) / 2
                spacing: Style.stepSnug
                AskButton { text: Words.tr("Skip"); onClicked: card.skip() }
                AskButton { text: Words.tr("Approve"); primary: true; onClicked: card.approve() }
            }
        }
    }
}
