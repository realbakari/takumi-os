// What a finished conversation did only to look: its risk 0 steps that changed nothing, folded behind one quiet
// line, "Worked for 4 s", with what it looked at beside it in a fainter ink. A press opens the receipts (StepCard,
// compact), each of which opens what it printed. A change, a failure, a skipped step or one that waits never folds:
// RunView shows those on their own. Opening jumps rather than slides: it is done often, and a slide reads as lag.
import QtQuick
import "../Look"
import "../Parts"

Column {
    id: fold
    property var steps: []            // the lookups, in order: {n, line, title, summary, state, out, at}
    property real startedAt: 0        // when it was asked, in seconds
    property AskState store: null
    property bool open: false
    signal disclosureChanged()
    visible: steps.length > 0
    spacing: Style.stepHair

    readonly property real endedAt: steps.reduce((m, s) => Math.max(m, Number(s.at || 0)), 0)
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

    Pressable {
        id: head
        width: fold.width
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
                color: Theme.withAlpha(Theme.foreground, head.hovered || head.activeFocus ? 1 : Style.textDim)
                Behavior on rotation { NumberAnimation { duration: Style.quick; easing.type: Easing.OutCubic } }
            }
        }
    }

    Column {
        visible: fold.open
        width: fold.width
        spacing: 0
        Repeater {
            model: fold.open ? fold.steps : []
            delegate: StepCard {
                required property var modelData
                width: fold.width
                step: modelData
                words: modelData.summary || (fold.store && fold.store.manifest ? fold.store.words(modelData.line ?? "") : "")
                onDisclosureChanged: fold.disclosureChanged()
            }
        }
    }
}
