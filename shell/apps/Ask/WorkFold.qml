// What a finished conversation did, folded behind one quiet line, "Worked for 4 s", with the names of its steps
// beside it in a fainter ink. Only steps that worked fold: a failure, a skipped step or one that waits never does,
// and what changed something is also said under the answer ("Changed 2 things", with Undo). A press opens the
// receipts (StepCard, compact), inset behind a rule so it is plain where the fold ends; each opens what it printed.
// Opening jumps rather than slides: it is done often, and a slide reads as lag.
import QtQuick
import "../Look"
import "../Parts"

Column {
    id: fold
    property var steps: []            // the lookups, in order: {n, line, title, summary, state, out, at}
    property real startedAt: 0        // when it was asked, in seconds
    property real endedAt: 0          // when its last step ended, folded or not, in seconds
    property AskState store: null
    property bool open: false
    signal disclosureChanged()
    visible: steps.length > 0
    spacing: Style.stepHair

    readonly property int seconds: startedAt > 0 && endedAt >= startedAt ? Math.max(1, Math.round(endedAt - startedAt)) : 0
    function took(s) {
        if (s < 60) return Words.tr("{n} s", { n: s });
        const m = Math.floor(s / 60), r = s % 60;
        return r ? Words.tr("{m} min {s} s", { m: m, s: r }) : Words.tr("{m} min", { m: m });
    }
    function titleOf(s) {
        if (s.title) return Words.tr(s.title);
        const w = s.summary || (store && store.manifest ? store.words(s.line ?? "") : "");
        return w ? Words.tr(w).split(/:\s+|：/)[0] : String(s.line ?? "").replace(/^takumi\s+/, "");
    }

    // The line reaches past the conversation's edge by its own inset, so its words sit on the answer's edge
    // and its wash still has room around them.
    Pressable {
        id: head
        x: -Style.stepTight
        width: fold.width + Style.stepTight * 2
        height: Math.max(Style.space(30), headRow.implicitHeight)
        radius: Style.slotRadius
        keyboard: true
        accessibleName: headWords.text + ". " + looked.text
        Accessible.checkable: true
        Accessible.checked: fold.open
        onClicked: { fold.disclosureChanged(); fold.open = !fold.open; }
        Row {
            id: headRow
            x: Style.stepTight
            width: parent.width - x * 2
            anchors.verticalCenter: parent.verticalCenter
            spacing: Style.stepSnug
            Label {
                id: headWords
                anchors.verticalCenter: parent.verticalCenter
                text: fold.seconds ? Words.tr("Worked for {time}", { time: fold.took(fold.seconds) })
                    : fold.steps.length === 1 ? Words.tr("Looked at one thing") : Words.tr("Looked at {n} things", { n: fold.steps.length })
                font.pixelSize: Style.body
                font.features: { "tnum": 1 }
                dim: Style.textDim
            }
            Label {
                id: looked
                anchors.verticalCenter: parent.verticalCenter
                width: Math.max(0, headRow.width - headWords.implicitWidth - chevron.width - headRow.spacing * 2)
                text: fold.steps.map(s => fold.titleOf(s)).join(" · ")
                font.pixelSize: Style.caption
                dim: Style.textFaint
                elide: Text.ElideRight
            }
            Icon {
                id: chevron
                anchors.verticalCenter: parent.verticalCenter
                name: "chevron"
                size: Style.iconSmall
                rotation: fold.open ? 90 : 0
                visible: GraphicsInfo.api !== GraphicsInfo.Software || Style.insideViewport(this)
                color: Theme.withAlpha(Theme.foreground, head.hovered || head.activeFocus ? 1 : Style.textDim)
                Behavior on rotation { NumberAnimation { duration: Style.quick; easing.type: Easing.OutCubic } }
            }
        }
    }

    Item {
        visible: fold.open
        width: fold.width
        height: receipts.implicitHeight
        // The rule stands on the answer's edge, and the receipts a step in from it: what the fold holds is
        // plain at a glance, beside the steps that stand outside it.
        Rectangle { width: Style.hairline * 2; height: parent.height; radius: width; color: Theme.tint(Style.lineHair * 2) }
        Column {
            id: receipts
            x: Style.stepGroup
            width: fold.width - x
            spacing: 0
            Repeater {
                model: fold.open ? fold.steps : []
                delegate: StepCard {
                    required property var modelData
                    width: receipts.width
                    step: modelData
                    words: modelData.summary || (fold.store && fold.store.manifest ? fold.store.words(modelData.line ?? "") : "")
                    onDisclosureChanged: fold.disclosureChanged()
                }
            }
        }
    }
}
