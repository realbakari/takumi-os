// What the guide says about the words typed: the sections that answer, best first. The arrows choose one while the keys
// stay in the find box. Under them, the same words for the assistant, which reads these pages too.
import QtQuick
import "../Look"
import "../Parts"

ListView {
    id: found
    property var guide: null
    signal opened()
    readonly property bool none: guide !== null && !guide.looking && guide.found.length === 0
    readonly property var lines: (guide ? guide.found : []).concat([{ ask: true }])
    property int chosen: 0
    onLinesChanged: chosen = 0
    function step(by) { chosen = Math.max(0, Math.min(lines.length - 1, chosen + by)); follow.row(chosen); }
    function take(i) {
        const l = lines[i ?? chosen];
        if (!l) return;
        if (l.ask) guide.askTakumi(guide.asked);
        else if (guide.go(l.page + (l.at ? "#" + l.at : ""))) opened();
    }
    model: lines
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    topMargin: Style.stepRegion
    bottomMargin: Style.stepRegionWide
    spacing: Style.rowGap
    Follow { id: follow; view: found }
    Fades { view: found }
    header: Label {
        visible: found.none
        width: found.width
        height: visible ? implicitHeight + Style.stepBlock : 0
        x: Style.stepGroup
        text: Words.tr("Nothing in the guide says that. Try one word, or ask Takumi.")
        dim: Style.textDim
        wrapMode: Text.WordWrap
        verticalAlignment: Text.AlignTop
    }
    delegate: WayRow {
        required property var modelData
        required property int index
        width: found.width
        chosen: index === found.chosen
        title: modelData.ask ? Words.tr("Ask Takumi: {words}", { words: found.guide.asked }) : modelData.title
        of: modelData.ask ? "" : modelData.of
        says: modelData.ask ? Words.tr("The assistant answers from the guide, and can do it for you") : modelData.says
        onClicked: found.take(index)
    }
}
