// One block of a note drawn for reading (Read.js): a heading, lines of writing, an item of a list, a box to
// tick, a quote, fenced code, a rule or a table. A box is a real box at the writing size; pressing it says
// ticked, and the page writes the tick into the note. Links open when pressed.
import QtQuick
import "../Look"
import "../Parts"

Item {
    id: part
    property var block: ({})
    property bool first: false
    property bool tickable: true             // false while the note cannot be written (another is on its way)
    signal ticked()

    readonly property string kind: block.kind || ""
    readonly property bool listed: kind === "item" || kind === "task"
    readonly property real step: Math.round(Sizes.writing * 1.5)                // an item's marker, and each depth
    readonly property real lineHeight: Math.round(Sizes.writing * Sizes.leading) // a line of writing, as drawn
    readonly property real lead: first ? 0 : kind === "heading" ? Style.stepBlock : kind === "code" || kind === "table" ? Style.stepSnug : listed ? Style.stepTight : 0
    readonly property real trail: kind === "heading" ? Style.stepTight : kind === "code" || kind === "table" ? Style.stepSnug : 0
    readonly property real indent: listed ? (block.depth || 0) * step : kind === "quote" ? Style.stepBlock : 0
    readonly property real wordsX: indent + (listed ? step : 0)
    readonly property real pad: kind === "code" ? Style.stepGroup : 0

    implicitHeight: kind === "gap" ? Math.round(Sizes.writing * 0.6)
                  : kind === "rule" ? Style.stepRegion
                  : lead + (kind === "code" ? codeText.implicitHeight + pad * 2 : words.implicitHeight) + trail

    // ---- A rule across the measure
    Rectangle {
        visible: part.kind === "rule"
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width; height: Style.hairline
        color: Theme.tint(Sizes.rule)
    }
    // ---- A quote's rail
    Rectangle {
        visible: part.kind === "quote"
        y: part.lead
        width: Sizes.rail; height: words.implicitHeight
        radius: width / 2
        color: Theme.tint(Style.textFaint)
    }
    // ---- An item's marker
    Text {
        visible: part.kind === "item"
        x: part.indent
        y: part.lead
        width: part.step - Style.stepTight
        height: part.lineHeight
        verticalAlignment: Text.AlignVCenter
        text: part.kind === "item" ? part.block.marker : ""
        color: Theme.withAlpha(Theme.foreground, Style.textDim)
        font.family: Style.uiFamily
        font.pixelSize: Sizes.writing
        font.features: { "tnum": 1 }
    }
    // ---- A box to tick, at the writing size
    Rectangle {
        id: box
        visible: part.kind === "task"
        readonly property bool done: part.block.done === true
        x: part.indent
        y: part.lead + Math.round((part.lineHeight - height) / 2)
        width: Sizes.writing; height: Sizes.writing
        radius: Style.stepTight
        color: done ? Theme.accent : tickArea.containsMouse && part.tickable ? Theme.tint(Style.fillHover) : "transparent"
        border.width: done ? 0 : Math.max(Style.hairline, Math.round(Sizes.writing / 10))
        border.color: Theme.withAlpha(Theme.foreground, tickArea.containsMouse && part.tickable ? Style.textDim : Style.textFaint)
        scale: tickArea.pressed && part.tickable ? Style.press : 1
        Behavior on scale { NumberAnimation { duration: Style.quick; easing.type: Easing.OutCubic } }
        Behavior on color { ColorAnimation { duration: Style.recolor } }
        Icon {
            visible: box.done
            anchors.centerIn: parent
            name: "check"
            size: Math.round(Sizes.writing * 0.875)
            color: Theme.accentInk
        }
        MouseArea {
            id: tickArea
            // A little more than the box answers the press, so it is not a small target
            anchors.fill: parent
            anchors.margins: -Style.stepTight
            enabled: part.kind === "task"
            hoverEnabled: true
            cursorShape: part.tickable ? Qt.PointingHandCursor : Qt.ArrowCursor
            Accessible.role: Accessible.CheckBox
            Accessible.checkable: true
            Accessible.checked: box.done
            Accessible.name: words.text.replace(/<[^>]*>/g, "")
            onClicked: if (part.tickable) part.ticked()
        }
    }
    // ---- Fenced code: its letters as they are, in the code face, on a faint ground
    Rectangle {
        visible: part.kind === "code"
        y: part.lead
        width: parent.width
        height: codeText.implicitHeight + part.pad * 2
        radius: Style.stepTight
        color: Theme.tint(Style.fillHover)
        Text {
            id: codeText
            x: part.pad; y: part.pad
            width: parent.width - part.pad * 2
            text: part.kind === "code" ? part.block.text : ""
            textFormat: Text.PlainText
            wrapMode: Text.WrapAtWordBoundaryOrAnywhere
            color: Theme.foreground
            font.family: Style.monoFamily
            font.pixelSize: Style.body
        }
    }
    // ---- The words: a heading, lines, an item, a box's words, a quote, a table
    Text {
        id: words
        visible: part.kind !== "code" && part.kind !== "rule" && part.kind !== "gap"
        x: part.wordsX
        y: part.lead
        width: parent.width - x
        text: part.kind === "table" ? part.block.md : part.block.html || ""
        textFormat: part.kind === "table" ? Text.MarkdownText : Text.RichText
        wrapMode: Text.Wrap
        lineHeight: Sizes.leading
        color: part.kind === "quote" ? Theme.withAlpha(Theme.foreground, Style.textDim)
             : part.kind === "task" && part.block.done ? Theme.withAlpha(Theme.foreground, Style.textDim) : Theme.foreground
        linkColor: Theme.accent
        font.family: Style.uiFamily
        font.pixelSize: part.kind !== "heading" ? Sizes.writing : part.block.level === 1 ? Style.heading : part.block.level === 2 ? Style.title : Sizes.writing
        font.weight: part.kind === "heading" ? Font.DemiBold : Font.Normal
        font.letterSpacing: part.kind === "heading" && part.block.level <= 1 ? Style.heading * Style.headingTracking : 0
        onLinkActivated: link => Qt.openUrlExternally(link)
        HoverHandler { cursorShape: words.hoveredLink !== "" ? Qt.PointingHandCursor : Qt.ArrowCursor }
    }
}
