// Apps as tiles, an icon over a name. The empty Palette shows one row of the apps you open most, then
// "All apps"; typing "apps" shows every app in a grid that scrolls. The Palette's field keeps the keys:
// it moves `currentIndex` here and opens the current app on Enter (Open.qml). A click opens one too.
import QtQuick
import "../Look"
import "../Parts"

TileGrid {
    id: grid
    property var apps: []                  // rows from `takumi palette index apps`: { id, title, icon, run }
    property bool selecting: true          // false: no tile is current (the selection is in the list)
    property bool full: false              // every app: a long name takes a second line instead of being cut
    signal opened(var app)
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

    cellHeight: full ? Style.appCellFull : Style.appCell
    model: apps
    currentIndex: -1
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
