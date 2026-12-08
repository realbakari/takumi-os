// The list lens: the folder as a ledger, a row an item. Its name; how big it is, as a figure and as a mark on
// the one size scale every row shares (a kilobyte, a megabyte, a gigabyte and a terabyte stand at even steps,
// their lines run faintly down the column, so a file a thousand times larger sits one step along); and when it
// last changed. A folder's size is how many items it holds, and it takes no mark, because its bytes were not
// counted. The row the keys are on has the accent's rail; what is chosen has the accent's wash. Pressing a
// heading orders by it.
import QtQuick
import "../Look"
import "../Parts"

Item {
    id: ledger
    property var store: null
    signal menu(real x, real y)
    readonly property alias list: rows
    readonly property int scaleX: width - Sizes.whenWidth - Sizes.sizeWidth - Sizes.scaleWidth - Style.stepGroup * 2

    component Heading: Pressable {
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

    // --- The headings, and the size scale's marks ---
    Item {
        id: headings
        anchors { left: parent.left; right: parent.right; top: parent.top }
        height: Sizes.segment
        Heading { x: Style.stepGroup + Style.iconSmall; words: Words.tr("Name"); order: "name" }
        Repeater {
            model: ["KB", "MB", "GB", "TB"]
            Label {
                required property string modelData
                required property int index
                x: ledger.scaleX + Math.round(Sizes.scaleWidth * (index + 1) / Sizes.sizeSpan) - width / 2
                anchors.verticalCenter: parent.verticalCenter
                text: modelData
                font.family: Style.monoFamily
                font.pixelSize: Style.micro
                dim: Style.textFaint
            }
        }
        Heading { x: ledger.scaleX + Sizes.scaleWidth + Style.stepGroup + Sizes.sizeWidth - width + Style.stepItem; words: Words.tr("Size"); order: "size" }
        Heading { anchors.right: parent.right; anchors.rightMargin: Style.stepGroup - Style.stepItem; words: Words.tr("Changed"); order: "changed" }
    }

    // The scale's lines, down the column only, where no words are.
    Repeater {
        model: Sizes.sizeSpan
        Rectangle {
            required property int index
            x: ledger.scaleX + Math.round(Sizes.scaleWidth * (index + 1) / Sizes.sizeSpan)
            y: headings.height
            width: Style.hairline
            height: Math.min(ledger.height - headings.height, rows.contentHeight)
            color: Theme.tint(Style.lineHighlight)
        }
    }

    ListView {
        id: rows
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

        delegate: Item {
            id: row
            required property var modelData
            required property int index
            readonly property bool chosen: ledger.store.chosen[modelData.name] === true
            readonly property bool here: ledger.store.current === index
            readonly property bool folder: modelData.kind === "folder"
            width: rows.width
            height: Sizes.row

            Rectangle {
                anchors.fill: parent
                anchors.leftMargin: Style.stepTight
                anchors.rightMargin: Style.stepTight
                radius: Style.slotRadius
                color: grip.taking ? Theme.accentTint(Style.fillTileOn) : row.chosen ? Theme.accentTint(Style.fillSelected) : grip.containsMouse ? Theme.tint(Style.fillHover) : "transparent"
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
                anchors { left: parent.left; leftMargin: Style.stepGroup; verticalCenter: parent.verticalCenter }
                item: row.modelData
                side: Style.iconSmall
                small: true
                chosen: row.chosen
            }
            Label {
                id: rowName
                anchors { left: mark.right; leftMargin: Style.stepItem; right: scaleCell.left; rightMargin: Style.stepGroup; verticalCenter: parent.verticalCenter }
                visible: ledger.store.renaming !== row.modelData.name
                text: row.modelData.name
                elide: Text.ElideMiddle
                dim: row.modelData.hidden ? Style.textFaint : 1
                font.weight: row.folder ? Font.DemiBold : Font.Medium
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
                width: Sizes.scaleWidth
                height: parent.height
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
                id: rowSize
                anchors { left: scaleCell.right; leftMargin: Style.stepGroup; verticalCenter: parent.verticalCenter }
                width: Sizes.sizeWidth
                horizontalAlignment: Text.AlignRight
                text: row.folder ? ledger.store.count(row.modelData) : row.modelData.kind === "link" ? Words.tr("nowhere") : ledger.store.size(row.modelData.size)
                font.family: Style.monoFamily
                font.pixelSize: Style.caption
                dim: Style.textDim
            }
            Label {
                anchors { right: parent.right; rightMargin: Style.stepGroup; verticalCenter: parent.verticalCenter }
                width: Sizes.whenWidth
                horizontalAlignment: Text.AlignRight
                text: ledger.store.when(row.modelData.modified)
                font.family: Style.monoFamily
                font.pixelSize: Style.caption
                dim: ledger.store.clock - row.modelData.modified < 86400 ? 1 : Style.textDim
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
        MouseArea {
            z: -1
            width: rows.width
            height: Math.max(rows.height, rows.contentHeight)
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: m => {
                ledger.store.chosen = ({});
                if (m.button === Qt.RightButton) { const p = mapToItem(null, m.x, m.y); ledger.menu(p.x, p.y); }
            }
        }
    }

    function show(i) { if (i >= 0) rows.positionViewAtIndex(i, ListView.Contain); }
    // Where the menu for the item under the keys opens: under its name, in the window.
    function pointOf(i) {
        const it = i >= 0 ? rows.itemAtIndex(i) : null;
        return it ? it.mapToItem(null, Style.stepRegionWide, it.height) : rows.mapToItem(null, Style.stepRegion, Style.stepRegion);
    }
    Connections {
        target: ledger.store
        function onCurrentChanged() { ledger.show(ledger.store.current); }
    }
}
