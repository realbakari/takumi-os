// The grid lens: the folder as what is in it looks. A picture is itself, small, in the shape it has; any other
// file a sheet with its ending; a folder its mark. Under each its name and one reading: a file's size, a
// folder's count. The same choice, the same item under the keys, as the list.
import QtQuick
import "../Look"
import "../Parts"

Item {
    id: tiles
    property var store: null
    signal menu(real x, real y)
    readonly property int columns: Math.max(1, Math.floor(width / Sizes.tile))

    FontMetrics { id: captionFont; font.family: Style.uiFamily; font.pixelSize: Style.caption; font.weight: Font.Medium }
    FontMetrics { id: cjkFont; font.family: Style.cjkFamily; font.pixelSize: Style.caption; font.weight: Font.Medium }
    FontMetrics { id: metaFont; font.family: Style.monoFamily; font.pixelSize: Style.caption; font.weight: Font.Medium }
    // The name's room: two lines of whichever is taller, Inter or the Japanese and Chinese face a name falls
    // back to, so those names get both of their lines too.
    readonly property int nameRoom: 2 * Math.ceil(Math.max(captionFont.height, cjkFont.height)) + Style.stepHair
    readonly property int rowHeight: Math.max(Sizes.tileHeight, Style.stepGroup * 2 + Sizes.thumb
        + Style.stepSnug + nameRoom + Style.stepHair + Math.ceil(metaFont.height))

    GridView {
        id: grid
        Follow { id: tileFollow; view: grid }
        Fades { view: grid }
        anchors.fill: parent
        clip: true
        cellWidth: Math.floor(width / tiles.columns)
        cellHeight: tiles.rowHeight
        model: tiles.store ? tiles.store.view : []
        currentIndex: tiles.store ? tiles.store.current : -1
        boundsBehavior: Flickable.StopAtBounds
        keyNavigationEnabled: false
        highlightFollowsCurrentItem: false
        cacheBuffer: tiles.rowHeight * 4
        property real keepY: 0
        property string keepFolder: ""
        onContentYChanged: if (count > 0) keepY = contentY
        onModelChanged: {
            const y = keepY, same = keepFolder === tiles.store.folder;
            keepFolder = tiles.store.folder;
            Qt.callLater(() => { grid.contentY = same ? Math.min(y, Math.max(0, grid.contentHeight - grid.height)) : 0; });
        }

        // A scope of its own: the list taking the keys back for a row does not take them from a name being typed in it.
        delegate: FocusScope {
            id: cell
            Accessible.role: Accessible.ListItem
            Accessible.name: tiles.store.spoken(modelData)
            Accessible.selectable: true; Accessible.selected: chosen; Accessible.focusable: true; Accessible.focused: here
            Accessible.onPressAction: tiles.store.pick(modelData.name)
            required property var modelData
            required property int index
            readonly property bool chosen: tiles.store.chosen[modelData.name] === true
            readonly property bool here: tiles.store.current === index
            readonly property real ink: tiles.store.cutHere[modelData.name] === true ? Style.textFaint : 1   // cut, to be pasted elsewhere
            width: grid.cellWidth
            height: grid.cellHeight

            Rectangle {
                anchors.fill: parent
                anchors.margins: Style.stepTight
                radius: Style.tileRadius
                Behavior on color { ColorAnimation { duration: Style.recolor } }
                color: grip.taking ? Theme.accentTint(Style.fillTileOn) : cell.chosen ? Theme.accentTint(Style.fillSelected) : grip.containsMouse ? Theme.tint(Style.fillHover) : "transparent"
                border.width: cell.here ? Style.hairline : 0
                border.color: Theme.accent
            }
            Kind {
                id: face
                // Software rendering can draw vector paths outside the grid's
                // clip when only a tile's caption is still in the viewport.
                visible: cell.y + y + height > grid.contentY && cell.y + y < grid.contentY + grid.height
                anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: Style.stepGroup }
                item: cell.modelData
                path: tiles.store.pathOf(cell.modelData)
                side: Sizes.thumb
                placeMark: k === "folder" ? tiles.store.placeGlyph(tiles.store.places?.places.find(p => p.path === face.path)?.kind) : ""
                chosen: cell.chosen
                transform: Translate {
                    y: grip.containsMouse && !Style.reduceMotion ? -Style.stepTight : 0
                    Behavior on y { NumberAnimation { duration: Style.glide; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.easeEnter } }
                }
                opacity: (cell.modelData.hidden ? Style.textFaint : 1) * cell.ink
            }
            Label {
                id: cellName
                anchors { left: parent.left; right: parent.right; top: face.bottom; topMargin: Style.stepSnug; leftMargin: Style.stepItem; rightMargin: Style.stepItem }
                visible: tiles.store.renaming !== cell.modelData.name
                text: cell.modelData.name
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WrapAtWordBoundaryOrAnywhere
                elide: Text.ElideRight  // Qt elides wrapped text only at its end; the ending is on the sheet above
                font.pixelSize: Style.caption
                // At most two lines, as many of the name's own lines as fit in its room whatever font it falls
                // back to: a tall Arabic face gets one, ending in an ellipsis. The reading under it never moves.
                maximumLineCount: Math.max(1, Math.min(2, Math.floor(tiles.nameRoom / Math.max(1, ownLine.implicitHeight))))
                height: Math.min(implicitHeight, tiles.nameRoom)
                clip: true
                Text { id: ownLine; visible: false; text: cellName.text; font: cellName.font; maximumLineCount: 1; textFormat: Text.PlainText }
                dim: (cell.modelData.hidden ? Style.textFaint : 1) * cell.ink
            }
            Rename {
                anchors { left: cellName.left; right: cellName.right; top: cellName.top }
                store: tiles.store
                item: cell.modelData
                centred: true
            }
            Label {
                anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: Style.stepGroup }
                width: parent.width - Style.stepItem * 2
                horizontalAlignment: Text.AlignHCenter
                text: cell.modelData.kind === "folder" ? tiles.store.count(cell.modelData) : cell.modelData.kind === "link" ? tiles.store.kindWords("link") : tiles.store.size(cell.modelData.size)
                font.family: Style.monoFamily
                font.pixelSize: Style.caption
                dim: Style.textFaint
            }
            Grip {
                id: grip
                store: tiles.store
                index: cell.index
                item: cell.modelData
                enabled: tiles.store.renaming !== cell.modelData.name
                onMenu: (x, y) => tiles.menu(x, y)
            }
        }

        PressArea {
            z: -1
            width: grid.width
            height: Math.max(grid.height, grid.contentHeight)
            onClicked: tiles.store.clearSelection()
            onAsked: (x, y) => { tiles.store.clearSelection(); const p = mapToItem(null, x, y); tiles.menu(p.x, p.y); }
        }
    }

    function show(i) { tileFollow.row(i); }
    // Where the menu for the item under the keys opens: under its name, in the window.
    function pointOf(i) {
        const it = i >= 0 ? grid.itemAtIndex(i) : null;
        return it ? it.mapToItem(null, Style.stepRegionWide, it.height) : grid.mapToItem(null, Style.stepRegion, Style.stepRegion);
    }
    // Position after the model has restored its scroll offset, and again when
    // resizing, opening Peek or switching lenses changes the visible rows.
    function revealCursor() {
        if (!visible || !store || store.current < 0) return;
        grid.forceLayout();
        show(store.current);
    }
    onVisibleChanged: if (visible) Qt.callLater(revealCursor)
    onWidthChanged: Qt.callLater(revealCursor)
    onHeightChanged: Qt.callLater(revealCursor)
    Connections {
        target: tiles.store
        function onRevealed() { Qt.callLater(tiles.revealCursor); }
        function onCurrentChanged() { Qt.callLater(tiles.revealCursor); }
    }
}
