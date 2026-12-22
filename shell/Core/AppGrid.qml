// Apps as tiles, an icon over a name. The empty Palette shows one row of the apps you open most, then
// "All apps"; typing "apps" shows every app in a grid that scrolls. The Palette's field keeps the keys:
// it moves `currentIndex` here and opens the current app on Enter (Open.qml). A click opens one too.
import QtQuick
import "../Look"
import "../Parts"

GridView {
    id: grid
    property var apps: []                  // rows from `takumi palette index apps`: { id, title, icon, run }
    property int columns: Style.appColumns
    property bool selecting: true          // false: no tile is current (the selection is in the list)
    property bool full: false              // every app: a long name takes a second line instead of being cut
    signal opened(var app)
    // One current item on the page, moved by the keys or the pointer: moving the pointer over a tile makes it
    // current (the owner sets currentIndex), and no tile draws a hover box of its own beside it. Only a real
    // move counts: a pointer resting where a tile appears, as the Palette opens or grows, takes nothing from the
    // keys. Its first report is only noted, and a report from the same place in the scene is ignored.
    signal pointed(int index)
    property point pointer: Qt.point(-1, -1)
    function pointerAt(item, x, y, index) {
        const p = item.mapToItem(null, x, y), seen = pointer.x >= 0;
        if (seen && p.x === pointer.x && p.y === pointer.y) return;
        pointer = p;
        if (seen && index !== currentIndex) pointed(index);
    }
    onVisibleChanged: pointer = Qt.point(-1, -1)
    // The words a name may lose on a tile's one line: a maker's, before the app's own name.
    readonly property var makers: ["Google", "Mozilla", "GNOME", "KDE", "Microsoft", "Proton", "Adobe", "JetBrains", "LibreOffice", "Computer"]
    function caption(name, room, metrics) {
        if (metrics.advanceWidth(name) <= room) return name;
        const m = name.match(/^(\S+)\s+(\S.*)$/);
        return m && makers.includes(m[1]) ? m[2] : name;
    }

    // How much of a row of tiles the grid shows, 0 to 1: a row goes as it passes the edge, never cut through a name.
    function sight(y) {
        const past = Math.max(contentY - y, y + cellHeight - contentY - height, 0);
        return Math.max(0, 1 - past / cellHeight);
    }

    function page(direction) {
        if (!count) return;
        const rows = Math.max(1, Math.floor(height / cellHeight));
        currentIndex = Math.max(0, Math.min(count - 1, currentIndex + direction * rows * columns));
    }

    cellWidth: Math.max(1, Math.floor(width / columns))
    cellHeight: full ? Style.appCellFull : Style.appCell
    // Keep neighbouring rows ready. The Core owns the opening animation,
    // so a delegate returning to view is fully opaque on its first frame.
    cacheBuffer: 2 * cellHeight
    highlightMoveDuration: Style.quick
    model: apps
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    currentIndex: -1
    keyNavigationEnabled: false
    // No highlight item: each tile draws its own wash, so it can fit what the tile holds.

    delegate: Pressable {
        id: tile
        required property var modelData
        required property int index
        readonly property bool current: grid.selecting && index === grid.currentIndex
        readonly property string iconPath: Faces.find(modelData.icon)
        width: grid.cellWidth; height: grid.cellHeight
        radius: Style.tileRadius
        accessibleName: modelData.title
        selected: false
        color: "transparent"
        opacity: grid.sight(y) * grid.sight(y)
        onClicked: grid.opened(modelData)
        onPointerMoved: (x, y) => grid.pointerAt(tile, x, y, index)
        // The current tile's light holds what is in it, its icon and its name, with the same room over the icon as under
        // the name: a tile whose name takes one line is not lit down to where a second would have been.
        Rectangle {
            z: -1
            anchors { left: parent.left; right: parent.right; leftMargin: Style.stepHair; rightMargin: Style.stepHair }
            height: caption.y + caption.height + face.y
            radius: Style.tileRadius
            visible: tile.current
            color: Theme.accentTint(Style.fillSelected)
            border.width: Style.hairline
            border.color: Theme.accentTint(Style.lineHair)
        }
        Item {
            id: face
            anchors.horizontalCenter: parent.horizontalCenter
            y: Style.stepSnug
            width: Math.max(1, Math.min(Style.appIcon, tile.width - Style.stepGroup)); height: width
            // Translate only the art. The caption and hit area stay put and Pressable scales the whole tile once.
            transform: Translate {
                y: tile.hovered && tile.current && !tile.pressed && !Style.reduceMotion ? -Style.stepHair : 0
                Behavior on y { NumberAnimation { duration: Style.quick; easing.type: Easing.OutCubic } }
            }
            // Takumi's own apps wear their icon; every other app its maker's, on Takumi's plate (Parts/AppIcon.qml).
            AppIcon {
                visible: !tile.modelData.glyph
                size: face.width
                source: tile.iconPath
                name: tile.modelData.title ?? ""
                lit: tile.current
            }
            // A glyph tile such as All apps: the stroke icon on a soft square.
            Rectangle {
                anchors.fill: parent
                visible: !!tile.modelData.glyph
                anchors.margins: Math.round(face.width * Style.platePad)
                radius: face.width * Style.plateRadius
                color: tile.current ? Theme.accentTint(Style.fillSlotCurrent) : Theme.tint(0.07)
                Bevel { radius: parent.radius; down: tile.pressed; lit: tile.current }
                Icon { anchors.centerIn: parent; name: tile.modelData.glyph ?? "apps"; size: Math.min(parent.width, Style.restAppIcon); color: tile.current ? Theme.accent : Theme.foreground }
            }
        }
        Label {
            id: caption
            anchors { top: face.bottom; topMargin: Style.stepTight; horizontalCenter: parent.horizontalCenter }
            width: Math.max(0, parent.width - Style.space(10))
            horizontalAlignment: Text.AlignHCenter
            // A name too long for its line first drops a leading maker's word that the rest still names ("Google
            // Chrome" is Chrome here). In the row of apps it is then cut short, so every caption is one line; among
            // every app it goes on to a second. The full name stays the tile's accessible name and what search matches.
            text: { captionMetrics.font; return grid.caption(tile.modelData.title ?? "", width, captionMetrics); }
            wrapMode: grid.full ? Text.Wrap : Text.NoWrap
            maximumLineCount: grid.full ? 2 : 1
            lineHeight: grid.full ? 0.95 : 1
            font.pixelSize: Style.caption
            color: tile.current ? Theme.foreground : Theme.tint(1 - Style.lineHair)
            elide: Text.ElideRight
            FontMetrics { id: captionMetrics; font: caption.font }
        }
    }
}
