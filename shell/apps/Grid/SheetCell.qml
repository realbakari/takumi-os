// One cell as it is drawn: words from the left and over the empty cells beside them, numbers from the right, a line
// for SPARK, a few words in red where there is no answer. Many of these are alive at once and each is used again as
// the sheet travels, so it holds little.
import QtQuick
import QtQuick.Shapes
import "../Look"

Item {
    id: cell
    property Cells home
    property int r: 0
    property int c: 0
    readonly property var it: home.seen(r, c, home.store.turn)
    readonly property var look: it && it.l ? it.l : null
    readonly property string kind: it ? it.k : ""
    readonly property bool head: r === 0 && home.store.info.heading === true
    // A heading over numbers stands over them, at the right.
    readonly property string side: look && look.side ? look.side : kind === "n" || head && home.numbersUnder(c, home.store.turn) ? "right" : kind === "b" || kind === "e" ? "middle" : "left"
    readonly property string words: !it || kind === "s" ? "" : kind === "e" ? Words.tr(it.t) : it.t
    readonly property real need: words === "" || kind !== "t" ? 0 : home.wide(words) * (said.font.weight === Font.DemiBold ? 1.05 : 1) + Sizes.cellPad * 2 + 1
    readonly property bool spills: kind === "t" && side === "left" && words !== "" && need > width

    Rectangle {
        anchors.fill: parent
        anchors.bottomMargin: Style.hairline
        visible: !!(cell.look && cell.look.fill)
        color: visible ? Theme.withAlpha(cell.home.tint(cell.look.fill), Sizes.wash) : "transparent"
    }
    Text {
        id: said
        textFormat: Text.PlainText
        visible: cell.words !== ""
        x: Sizes.cellPad
        width: (cell.spills ? cell.home.roomFor(cell.r, cell.c, cell.need, cell.home.store.turn) : cell.width) - Sizes.cellPad * 2
        height: cell.height
        text: cell.kind === "n" ? cell.home.fitted(cell.it, cell.width - Sizes.cellPad * 2) : cell.words
        color: cell.kind === "e" ? Theme.dangerText : cell.look && cell.look.ink ? cell.home.ink(cell.look.ink) : Theme.foreground
        font.family: Style.uiFamily
        font.pixelSize: Sizes.text
        font.weight: cell.head || cell.look && cell.look.bold ? Font.DemiBold : Font.Medium
        font.italic: !!(cell.look && cell.look.italic)
        font.features: { "tnum": 1 }
        elide: Text.ElideRight
        maximumLineCount: 1
        verticalAlignment: Text.AlignVCenter
        horizontalAlignment: cell.side === "right" ? Text.AlignRight : cell.side === "middle" ? Text.AlignHCenter : Text.AlignLeft
        renderType: Text.NativeRendering
    }
    Loader {
        active: cell.kind === "s"
        anchors { fill: parent; margins: Style.stepSnug }
        sourceComponent: Shape {
            id: line
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: cell.look && cell.look.ink ? cell.home.ink(cell.look.ink) : Theme.accentText
                strokeWidth: 1.5
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap
                joinStyle: ShapePath.RoundJoin
                PathSvg {
                    path: {
                        const p = cell.it && cell.it.p ? cell.it.p : [];
                        let s = "";
                        for (let i = 0; i < p.length; i++) s += (i ? " L " : "M ") + Math.round(i / Math.max(1, p.length - 1) * line.width * 10) / 10 + " " + Math.round((1 - p[i]) * line.height * 10) / 10;
                        return s || "M 0 0";
                    }
                }
            }
        }
    }
}
