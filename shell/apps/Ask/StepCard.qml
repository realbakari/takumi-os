// A short receipt after a step ends. Its exact command is always open before approval. A step that worked says
// nothing more than its name (its tick says it ran); one put back since says so.
// Only the active question has working buttons. Composer guards keyboard approval.
import QtQuick
import "../Look"
import "../Parts"
import "../Look/Undo.js" as Undo

Rectangle {
    id: card
    property var step: ({})
    property string words: ""
    property bool answerable: false
    property AskState store: null        // the commands' ABOUT blocks: whether a change can be put back, and sudo
    signal approve()
    signal skip()
    signal disclosureChanged()
    readonly property string st: step.state ?? ""
    readonly property int risk: step.risk ?? 0
    readonly property bool waiting: st === "waiting"
    readonly property bool failed: st === "failed"
    readonly property bool settled: ["done", "failed", "interrupted", "skipped"].includes(st)
    readonly property string out: String(step.out ?? "").split("\n").filter(l => l.trim() !== "").slice(-AskStyle.outLines).join("\n")
    readonly property string summary: words ? Words.tr(words) : ""
    // A manifest summary often has a short name followed by a colon and usage notes.
    // Keep every word before approval and when inspecting a receipt.
    readonly property string title: step.title ? Words.tr(step.title)
        : summary.split(/:\s+|：/)[0] || String(step.line ?? "").replace(/^takumi\s+/, "") || Words.tr("Action")
    property bool expanded: false
    onStChanged: expanded = false
    readonly property bool compact: settled && !expanded

    width: parent ? parent.width : 0
    implicitHeight: body.implicitHeight + body.y * 2
    height: implicitHeight
    radius: Style.fieldRadius
    color: compact ? "transparent" : Theme.surface
    border.width: compact ? 0 : Style.hairline
    // A wait is amber once: its rail and its words. The rim and the bell stay neutral.
    border.color: Theme.tint(Style.lineHair)
    Accessible.role: Accessible.Grouping
    Accessible.name: action.text + ". " + stateWords.text

    property bool arriving: false
    opacity: arriving ? 0 : 1
    transform: Translate { id: rise; y: card.arriving && !Style.reduceMotion ? Style.stepSnug : 0 }
    Component.onCompleted: if (arriving) arrive.start()
    ParallelAnimation {
        id: arrive
        NumberAnimation { target: card; property: "opacity"; to: 1; duration: Style.calmFade; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.easeEnter }
        NumberAnimation { target: rise; property: "y"; to: 0; duration: Style.enter; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.easeEnter }
    }

    Rectangle {
        visible: card.waiting
        x: 0; y: card.radius
        width: AskStyle.rail; height: card.height - card.radius * 2
        color: Theme.waiting
    }

    Column {
        id: body
        // A finished step is a line of the answer: its mark and words stand where the answer's do.
        x: card.compact ? 0 : Style.stepGroup
        y: card.compact ? Style.stepHair : Style.stepItem
        width: Math.max(1, card.width - x * 2)
        spacing: Style.stepItem

        Item {
            id: heading
            width: parent.width
            readonly property int rightInset: card.settled ? AskStyle.slot : 0
            readonly property int available: Math.max(1, width - action.x - rightInset)
            readonly property bool stacked: available < Math.ceil(stateWords.implicitWidth)
                + (card.compact ? Style.iconSlot * 2 : Style.space(152))
            height: Math.max(AskStyle.slot, heading.stacked ? action.height + Style.stepTight + stateWords.height : Math.max(action.height, stateWords.height))

            AppAction {
                id: disclose
                visible: card.settled
                anchors { fill: parent; margins: -body.y / 2; leftMargin: card.compact ? -Style.stepItem : -body.y / 2; rightMargin: anchors.leftMargin }
                radius: card.radius - Style.stepTight
                flat: true
                accessibleName: (card.expanded ? Words.tr("Hide") : Words.tr("Show")) + " · " + card.title
                Accessible.description: stateWords.text
                Accessible.checkable: true
                Accessible.checked: card.expanded
                onClicked: { card.disclosureChanged(); card.expanded = !card.expanded; }
            }
            Item {
                id: mark
                width: card.compact ? Style.iconSmall : AskStyle.slot; height: AskStyle.slot
                anchors.verticalCenter: parent.verticalCenter
                Ring { anchors.centerIn: parent; visible: card.st === "running" }
                Icon {
                    opacity: GraphicsInfo.api !== GraphicsInfo.Software || Style.insideViewport(this) ? 1 : 0
                    anchors.centerIn: parent
                    visible: card.st !== "running" && card.st !== "skipped"
                    name: card.st === "done" ? "check" : card.failed ? "cross" : card.waiting ? "bell" : "clock"
                    size: card.compact ? Style.iconSmall : Style.icon
                    color: card.failed ? Theme.danger : Theme.withAlpha(Theme.foreground, Style.textDim)
                }
                Rectangle {
                    anchors.centerIn: parent
                    visible: card.st === "skipped"
                    width: Style.threadNode; height: width; radius: width / 2
                    color: "transparent"
                    border.width: Style.hairline
                    border.color: Theme.tint(Style.textDim)
                }
            }
            Label {
                id: action
                x: mark.width + Style.stepSnug
                y: heading.stacked ? 0 : (parent.height - height) / 2
                width: heading.available - (heading.stacked ? 0 : stateWords.width + Style.stepGroup)
                text: card.settled ? card.title : card.summary || card.title
                font.pixelSize: card.compact ? Style.caption : Style.body
                dim: card.compact ? Style.textDim : 1
                wrapMode: card.compact ? Text.NoWrap : Text.Wrap
                elide: card.compact ? Text.ElideRight : Text.ElideNone
            }
            Label {
                id: stateWords
                x: heading.stacked ? action.x : parent.width - heading.rightInset - width
                y: heading.stacked ? action.height + Style.stepTight : (parent.height - height) / 2
                width: heading.stacked ? heading.available : Math.ceil(implicitWidth) + Style.stepHair
                wrapMode: Text.Wrap
                elide: Text.ElideNone
                micro: true
                font.weight: card.compact ? Font.Normal : Font.DemiBold
                text: card.waiting ? Words.tr("Waits for you")
                    : card.failed ? Words.tr("Did not work")
                    : card.st === "interrupted" ? Words.tr("Interrupted")
                    : card.st === "skipped" ? Words.tr("Skipped")
                    : card.st === "approved" ? Words.tr("Approved")
                    : card.st === "running" ? Words.tr("Running")
                    : card.st === "done" ? (card.step.undone ? Words.tr("Put back") : "")
                    : card.risk > 0 ? Words.tr("Asks before it runs") : Words.tr("Next")
                color: card.waiting ? Theme.waitingText
                    : card.failed ? Theme.dangerText : Theme.withAlpha(Theme.foreground, Style.textDim)
            }
            Icon {
                opacity: GraphicsInfo.api !== GraphicsInfo.Software || Style.insideViewport(this) ? 1 : 0
                visible: card.settled
                anchors { right: parent.right; rightMargin: card.compact ? 0 : Style.stepTight; verticalCenter: parent.verticalCenter }
                name: "chevron"
                size: Style.iconSmall
                color: Theme.tint(Style.textDim)
                rotation: card.expanded ? 90 : 0
                Behavior on rotation { NumberAnimation { duration: Style.quick; easing.type: Easing.OutCubic } }
            }
        }

        Column {
            x: heading.stacked ? 0 : action.x
            width: parent.width - x
            visible: !card.settled || card.expanded
            spacing: Style.stepSnug
            Label {
                width: parent.width
                visible: card.expanded && text !== ""
                text: card.summary !== card.title ? card.summary : ""
                dim: Style.textDim
                wrapMode: Text.Wrap
                elide: Text.ElideNone
            }
            Label {
                width: parent.width
                visible: text !== ""
                text: card.step.line ?? ""
                font.family: Style.monoFamily
                font.pixelSize: Style.caption
                wrapMode: Text.Wrap
                elide: Text.ElideNone
            }
            Label {
                width: parent.width
                visible: card.expanded && text !== ""
                text: card.out
                font.family: Style.monoFamily
                font.pixelSize: Style.caption
                dim: Style.textDim
                wrapMode: Text.Wrap
                elide: Text.ElideNone
            }
            Label {
                visible: card.st === "done"
                width: parent.width
                micro: true
                wrapMode: Text.Wrap
                elide: Text.ElideNone
                text: card.risk === 2 ? Words.tr("Big change") : card.risk === 1 ? Words.tr("Asked first") : Words.tr("Ran at once")
            }
        }

        Item {
            width: parent.width
            id: decision
            readonly property bool stacked: width < buttons.width + Style.space(220)
            height: stacked ? howWords.height + Style.stepItem + buttons.height : Math.max(buttons.height, howWords.height)
            visible: card.waiting && card.answerable
            Label {
                id: howWords
                x: heading.stacked ? 0 : action.x
                y: decision.stacked ? 0 : (parent.height - height) / 2
                width: parent.width - x - (decision.stacked ? 0 : buttons.width + Style.stepGroup)
                // What the person weighs before they approve: whether it can be put back and what would not come back (the
                // command's undo: line, docs/undo.md) and, only for a command that declares sudo, that it asks for a password.
                // The keys are said once, in the field below (Composer.qml).
                readonly property var back: card.store ? card.store.undo(card.step.line ?? "") : ({ how: "", stays: "" })
                readonly property bool password: card.store ? card.store.sudo(card.step.line ?? "") : false
                text: [card.risk >= 2 ? Words.tr("A big change") : "",
                       Undo.sentence(back.how, back.stays, Words.tr),
                       password ? Words.tr("Asks for your password") : ""].filter(x => x !== "").join(" · ")
                font.pixelSize: Style.caption
                dim: Style.textDim
                wrapMode: Text.Wrap
                elide: Text.ElideNone
            }
            Row {
                id: buttons
                anchors.right: parent.right
                y: decision.stacked ? howWords.height + Style.stepItem : (parent.height - height) / 2
                spacing: Style.stepSnug
                AskButton { text: Words.tr("Skip"); flat: true; onClicked: card.skip() }
                AskButton { text: Words.tr("Approve"); primary: true; guarded: true; careful: card.risk >= 2; onClicked: card.approve() }
            }
        }
    }
}
