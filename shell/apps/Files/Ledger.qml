// The list lens: the folder as a ledger, a row an item. Its name; how big it is, as a figure and as a mark on
// the one size scale every row shares (a kilobyte, a megabyte, a gigabyte and a terabyte stand at even steps,
// their lines run faintly down the column, so a file a thousand times larger sits one step along); and when it
// last changed. A folder's size is how many items it holds, and it takes no mark, because its bytes were not
// counted; a folder that holds only folders shows no scale at all. The row the keys are on has the accent's rail; what is chosen has the accent's wash; what is cut is
// faint until it is pasted. Pressing a heading orders by it.
//
// The name comes first and keeps its room: where the list is narrow (a small window, Peek open) the size scale
// narrows and then is left out, then when it changed, then its size, so a name is never pushed out by its
// readings. The figures' columns are as wide as their widest reading in this language and type size. Nothing is
// drawn outside the list.
import QtQuick
import "../Look"
import "../Parts"

Item {
    id: ledger
    property var store: null
    signal menu(real x, real y)
    readonly property alias list: rows
    clip: true

    // --- The columns, from the right ---
    // As Label draws them: its tabular figures and tracking. Native rendering hints each glyph to whole pixels,
    // which the measure does not, so every column keeps a tight step of slack and never cuts its own reading.
    FontMetrics { id: figures; font.family: Style.monoFamily; font.pixelSize: Style.caption; font.weight: Font.Medium
                  font.features: { "tnum": 1 }; font.letterSpacing: Style.body * Style.tracking(Style.body) }
    readonly property int gap: Style.stepGroup
    readonly property int lead: Style.stepGroup + Style.iconSmall + Style.stepItem    // where a name starts
    readonly property int whenW: {
        void figures.font;      // measured again once the font is set, not with the default it starts with
        const old = new Date(2024, 11, 30, 23, 59), sat = new Date(2026, 0, 3, 23, 59);
        const said = [Words.tr("Yesterday {time}", { time: "00:00" }), Words.date(sat, "ddd") + " 00:00",
                      Words.date(old, "d MMM yyyy"), Words.tr("{n} min ago", { n: 59 })];
        return Math.ceil(Math.max(...said.map(w => figures.advanceWidth(w)))) + Style.stepTight;
    }
    readonly property int sizeW: {
        if (!store) return 0;
        void figures.font;
        // Every reading the column can say: the widest size, a folder of tens of thousands, one that cannot be
        // read, a link to nothing. Anything wider still is cut short with an ellipsis (Label), never over the name.
        const said = [store.size(1023), "1023 " + Words.tr("KB"), Words.n(99999, "{n} item", "{n} items"), Words.tr("cannot be read"), Words.tr("nowhere")];
        return Math.ceil(Math.max(...said.map(w => figures.advanceWidth(w)))) + Style.stepTight;
    }
    readonly property int room: width - lead - gap
    readonly property bool showSize: room - sizeW - gap >= Sizes.nameMin
    readonly property bool showWhen: showSize && room - sizeW - whenW - gap * 2 >= Sizes.nameMin
    readonly property bool sized: store !== null && store.view.some(i => i.kind !== "folder")   // something here has a size to mark
    readonly property int scaleW: {
        if (!sized) return 0;
        const free = room - sizeW - whenW - gap * 3 - Sizes.nameRoom;
        return showWhen && free >= Sizes.scaleMin ? Math.min(Sizes.scaleWidth, free) : 0;
    }
    readonly property int whenX: width - gap - whenW
    readonly property int sizeX: (showWhen ? whenX - gap : width - gap) - sizeW
    readonly property int scaleX: sizeX - gap - scaleW
    readonly property int nameRight: scaleW > 0 ? scaleX - gap : showSize ? sizeX - gap : width - gap

    component Heading: Pressable {   // keys: the three orders in the bar are Tab stops
        id: heading
        property string words: ""
        property string order: ""
        width: headingWords.implicitWidth + Style.stepItem * 2
        height: Sizes.segment
        radius: Style.slotRadius
        accessibleName: words
        onClicked: ledger.store.order = order
        Head {
            id: headingWords
            anchors.centerIn: parent
            text: heading.words
            dim: ledger.store.order === heading.order ? 1 : Style.textMicro
        }
    }

    // --- The headings, and the size scale's marks: each heading ends where its figures end ---
    Item {
        id: headings
        anchors { left: parent.left; right: parent.right; top: parent.top }
        height: Sizes.segment
        Heading { x: ledger.lead - Style.stepItem; words: Words.tr("Name"); order: "name" }
        Repeater {
            model: ledger.scaleW > 0 ? [Words.tr("KB"), Words.tr("MB"), Words.tr("GB"), Words.tr("TB")] : []
            Label {
                required property string modelData
                required property int index
                x: ledger.scaleX + Math.round(ledger.scaleW * (index + 1) / Sizes.sizeSpan) - width / 2
                anchors.verticalCenter: parent.verticalCenter
                text: modelData
                font.family: Style.monoFamily
                font.pixelSize: Style.micro
                dim: Style.textFaint
            }
        }
        Heading { visible: ledger.showSize; x: ledger.sizeX + ledger.sizeW - width + Style.stepItem; words: Words.tr("Size"); order: "size" }
        Heading { visible: ledger.showWhen; x: ledger.whenX + ledger.whenW - width + Style.stepItem; words: Words.tr("Changed"); order: "changed" }
    }

    // The scale's lines, down the column only, where no words are.
    Repeater {
        model: ledger.scaleW > 0 ? Sizes.sizeSpan : 0
        Rectangle {
            required property int index
            x: ledger.scaleX + Math.round(ledger.scaleW * (index + 1) / Sizes.sizeSpan)
            y: headings.height
            width: Style.hairline
            height: Math.min(ledger.height - headings.height, rows.contentHeight)
            color: Theme.tint(Style.lineHighlight)
        }
    }

    ListView {
        id: rows
        Follow { id: rowFollow; view: rows }
        Fades { view: rows }
        anchors { left: parent.left; right: parent.right; top: headings.bottom; bottom: parent.bottom }
        clip: true
        model: ledger.store ? ledger.store.view : []
        currentIndex: ledger.store ? ledger.store.current : -1
        boundsBehavior: Flickable.StopAtBounds
        keyNavigationEnabled: false
        highlightFollowsCurrentItem: false
        cacheBuffer: Sizes.row * 20
        // A folder read again keeps its place in the list.
        property real keepY: 0
        property string keepFolder: ""
        onContentYChanged: if (count > 0) keepY = contentY
        onModelChanged: {
            const y = keepY, same = keepFolder === ledger.store.folder;
            keepFolder = ledger.store.folder;
            Qt.callLater(() => { rows.contentY = same ? Math.min(y, Math.max(0, rows.contentHeight - rows.height)) : 0; });
        }

        // A scope of its own: the list taking the keys back for a row does not take them from a name being typed in it.
        delegate: FocusScope {
            id: row
            Accessible.role: Accessible.ListItem
            Accessible.name: ledger.store.spoken(modelData)
            Accessible.selectable: true; Accessible.selected: chosen; Accessible.focusable: true; Accessible.focused: here
            Accessible.onPressAction: ledger.store.pick(modelData.name)
            required property var modelData
            required property int index
            readonly property bool chosen: ledger.store.chosen[modelData.name] === true
            readonly property bool here: ledger.store.current === index
            readonly property bool folder: modelData.kind === "folder"
            readonly property real ink: ledger.store.cutHere[modelData.name] === true ? Style.textFaint : 1
            width: rows.width
            height: Sizes.row

            Rectangle {
                anchors.fill: parent
                anchors.leftMargin: Style.stepTight
                anchors.rightMargin: Style.stepTight
                radius: Style.slotRadius
                Behavior on color { ColorAnimation { duration: Style.recolor } }
                color: grip.taking ? Theme.accentTint(Style.fillTileOn) : row.chosen ? Theme.accentTint(Style.fillTileOn) : grip.containsMouse ? Theme.tint(Style.fillHover) : "transparent"
            }
            Rectangle {
                anchors { left: parent.left; leftMargin: Style.stepTight; verticalCenter: parent.verticalCenter }
                width: Style.stepHair
                height: parent.height - Style.stepItem
                radius: width / 2
                color: Theme.accent
                visible: row.here
            }
            Kind {
                id: mark
                visible: ledger.visible && row.y + y + height > rows.contentY && row.y + y < rows.contentY + rows.height
                anchors { left: parent.left; leftMargin: Style.stepGroup; verticalCenter: parent.verticalCenter }
                item: row.modelData
                side: Style.iconSmall
                small: true
                chosen: row.chosen
                opacity: row.ink
            }
            // In the Trash: where it came from and when it went, after its name, faint.
            readonly property string origin: ledger.store.trashedFrom(modelData)
            FileName {
                id: rowName
                x: ledger.lead
                width: row.origin === "" ? ledger.nameRight - ledger.lead : Math.min(implicitWidth, Math.round((ledger.nameRight - ledger.lead) * 0.6))
                height: parent.height
                visible: ledger.store.renaming !== row.modelData.name
                name: row.modelData.name
                folder: row.folder
                dim: (row.modelData.hidden ? Style.textFaint : 1) * row.ink
                weight: row.folder ? Font.DemiBold : Font.Medium
            }
            Label {
                visible: row.origin !== "" && rowName.visible
                x: rowName.x + rowName.width + Style.stepGroup
                width: Math.max(0, ledger.nameRight - x)
                anchors.verticalCenter: parent.verticalCenter
                text: row.origin
                elide: Text.ElideRight
                font.pixelSize: Style.caption
                dim: Style.textFaint * row.ink
            }
            Rename {
                anchors { left: rowName.left; right: rowName.right; verticalCenter: parent.verticalCenter }
                store: ledger.store
                item: row.modelData
            }
            // Its place on the size scale.
            Item {
                id: scaleCell
                x: ledger.scaleX
                width: ledger.scaleW
                height: parent.height
                visible: ledger.scaleW > 0
                opacity: row.ink
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: !row.folder && row.modelData.kind !== "link" && row.modelData.size > 0
                    width: Math.max(Sizes.gauge, Math.round(parent.width * ledger.store.sizeAt(row.modelData.size)))
                    height: Sizes.gauge
                    radius: height / 2
                    color: row.chosen ? Theme.accent : Theme.withAlpha(Theme.foreground, row.here ? Style.textDim : Style.textFaint)
                }
            }
            Label {
                x: ledger.sizeX
                width: ledger.sizeW
                anchors.verticalCenter: parent.verticalCenter
                visible: ledger.showSize
                horizontalAlignment: Text.AlignRight
                text: row.folder ? ledger.store.count(row.modelData) : row.modelData.kind === "link" ? Words.tr("nowhere") : ledger.store.size(row.modelData.size)
                font.family: Style.monoFamily
                font.pixelSize: Style.caption
                dim: Style.textDim * row.ink
            }
            Label {
                x: ledger.whenX
                width: ledger.whenW
                anchors.verticalCenter: parent.verticalCenter
                visible: ledger.showWhen
                horizontalAlignment: Text.AlignRight
                text: ledger.store.when(row.modelData.modified)
                font.family: Style.monoFamily
                font.pixelSize: Style.caption
                dim: (ledger.store.clock - row.modelData.modified < 86400 ? 1 : Style.textDim) * row.ink
            }
            Grip {
                id: grip
                store: ledger.store
                index: row.index
                item: row.modelData
                enabled: ledger.store.renaming !== row.modelData.name
                onMenu: (x, y) => ledger.menu(x, y)
            }
        }

        // Pressing where there is no row lets the choice go, and the right button asks about the folder itself.
        PressArea {
            z: -1
            width: rows.width
            height: Math.max(rows.height, rows.contentHeight)
            onClicked: ledger.store.clearSelection()
            onAsked: (x, y) => { ledger.store.clearSelection(); const p = mapToItem(null, x, y); ledger.menu(p.x, p.y); }
        }
    }

    function show(i) { rowFollow.row(i); }
    // Where the menu for the item under the keys opens: under its name, in the window.
    function pointOf(i) {
        const it = i >= 0 ? rows.itemAtIndex(i) : null;
        return it ? it.mapToItem(null, Style.stepRegionWide, it.height) : rows.mapToItem(null, Style.stepRegion, Style.stepRegion);
    }
    // Position after the model has restored its scroll offset, and again when
    // resizing, opening Peek or switching lenses changes the visible rows.
    function revealCursor() {
        if (!visible || !store || store.current < 0) return;
        rows.forceLayout();
        show(store.current);
    }
    onVisibleChanged: if (visible) Qt.callLater(revealCursor)
    onWidthChanged: Qt.callLater(revealCursor)
    onHeightChanged: Qt.callLater(revealCursor)
    Connections {
        target: ledger.store
        function onRevealed() { Qt.callLater(ledger.revealCursor); }
        function onCurrentChanged() { Qt.callLater(ledger.revealCursor); }
    }
}
