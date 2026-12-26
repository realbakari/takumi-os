// One page, drawn as it is scrolled to. Its headings stand beside it where there is room, the one being read in full ink.
import QtQuick
import "../Look"
import "../Parts"

Item {
    id: reading
    property var guide: null
    readonly property var page: guide ? guide.page : null
    readonly property var blocks: page ? page.blocks : []
    readonly property bool outlined: width >= Sizes.outlineAbove - Sizes.contents && heads.length > 2
    readonly property var heads: blocks.map((b, i) => ({ at: i, s: b.s, id: b.id, n: b.n, t: b.t })).filter(b => b.t === "h" && b.n === 2)
    function scroll(by) { list.contentY = Math.max(list.originY - list.topMargin, Math.min(Math.max(list.originY - list.topMargin, list.originY + list.contentHeight + list.bottomMargin - list.height), list.contentY + by)); }
    readonly property real screenful: list.height - Style.stepRegionWide * 2
    function top() { list.positionViewAtBeginning(); }
    function end() { list.positionViewAtEnd(); }
    // The heading asked for, else the top. A list first guesses how tall what it has not drawn is, so it is told twice.
    function arrive() {
        const i = guide.section === "" ? -1 : blocks.findIndex(b => b.t === "h" && b.id === guide.section);
        if (i < 0) { top(); return; }
        list.positionViewAtIndex(i, ListView.Beginning);
        Qt.callLater(() => list.positionViewAtIndex(i, ListView.Beginning));
    }
    Connections { target: reading.guide; function onArrived() { Qt.callLater(reading.arrive); } }
    Component.onCompleted: if (page) Qt.callLater(arrive)

    ListView {
        id: list
        readonly property real side: Math.max(Style.stepRegionWide, (width - Sizes.measure) / 2)
        anchors { left: parent.left; right: reading.outlined ? outline.left : parent.right; top: parent.top; bottom: parent.bottom }
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        topMargin: Style.stepRegionWide
        bottomMargin: Style.stepRegionWide
        cacheBuffer: height
        model: reading.blocks
        Follow { view: list }
        Fades { view: list }
        header: Column {
            x: list.side
            width: list.width - list.side * 2
            bottomPadding: Style.stepGroup
            spacing: Style.stepTight
            Label { width: parent.width; text: reading.page?.group ?? ""; font.pixelSize: Style.caption; dim: Style.textDim }
            Label {
                width: parent.width
                text: reading.page?.title ?? ""
                wrapMode: Text.WordWrap
                font.pixelSize: Style.display
                font.weight: Font.DemiBold
                Accessible.role: Accessible.Heading
                Accessible.name: text
            }
        }
        delegate: Part {
            required property var modelData
            required property int index
            x: list.side
            width: list.width - list.side * 2
            block: modelData
            guide: reading.guide
            first: index === 0
        }
        footer: Column {
            x: list.side
            width: list.width - list.side * 2
            topPadding: Style.space(36)
            spacing: Style.stepItem
            Rectangle { width: parent.width; height: Style.hairline; color: Theme.tint(Style.lineHair) }
            WayRow {
                visible: reading.guide?.next !== null
                x: -Style.stepGroup
                width: parent.width + Style.stepGroup * 2
                title: Words.tr("Next: {page}", { page: reading.guide?.next?.title ?? "" })
                says: reading.guide?.next?.what ?? ""
                onClicked: reading.guide.go(reading.guide.next.id)
            }
        }
    }
    ListView {
        id: outline
        visible: reading.outlined
        anchors { right: parent.right; rightMargin: Style.stepBlock; top: parent.top; topMargin: Style.space(64); bottom: parent.bottom }
        width: Sizes.outline
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        // The last heading at or over the top of what is seen.
        readonly property int now: {
            list.contentY;
            const seen = list.indexAt(list.side + 1, list.contentY + Style.space(80));
            let on = 0;
            reading.heads.forEach((h, i) => { if (h.at <= seen) on = i; });
            return on;
        }
        model: reading.heads
        Follow { view: outline }
        Fades { view: outline }
        header: Label { width: outline.width; height: Style.sectionHeight; leftPadding: Style.stepGroup; micro: true; text: Words.tr("On this page") }
        delegate: Pressable {
            id: head
            required property var modelData
            required property int index
            readonly property bool on: index === outline.now
            width: outline.width
            height: word.implicitHeight + Style.stepSnug * 2
            radius: Style.slotRadius
            keyboard: true
            accessibleName: modelData.s
            onClicked: reading.guide.go("#" + modelData.id)
            Label {
                id: word
                anchors { left: parent.left; right: parent.right; margins: Style.stepGroup; verticalCenter: parent.verticalCenter }
                text: head.modelData.s
                wrapMode: Text.WordWrap
                font.pixelSize: Style.caption
                font.weight: head.on ? Font.DemiBold : Font.Normal
                dim: head.on || head.hovered ? 1 : Style.textDim
            }
        }
    }
}
