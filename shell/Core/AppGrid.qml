// Apps as tiles, an icon over a name. The empty Palette shows one row of the apps you open most, then
// "All apps"; typing "apps" shows every app in a grid that scrolls. The Palette's field keeps the keys:
// it moves `currentIndex` here and opens the current app on Enter (Open.qml). A click opens one too.
import QtQuick
import Quickshell
import "../Look"
import "../Parts"

GridView {
    id: grid
    property var apps: []                  // rows from `takumi palette index apps`: { id, title, icon, run }
    property int columns: Style.appColumns
    property bool selecting: true          // false: no tile is current (the selection is in the list)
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

    function page(direction) {
        if (!count) return;
        const rows = Math.max(1, Math.floor(height / cellHeight));
        currentIndex = Math.max(0, Math.min(count - 1, currentIndex + direction * rows * columns));
    }

    cellWidth: Math.max(1, Math.floor(width / columns))
    cellHeight: Style.appCell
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
        readonly property string iconPath: !modelData.icon ? "" : modelData.icon.startsWith("/") ? ("file://" + modelData.icon) : Quickshell.iconPath(modelData.icon, true)
        width: grid.cellWidth; height: grid.cellHeight
        radius: Style.tileRadius
        accessibleName: modelData.title
        selected: false
        color: "transparent"
        onClicked: grid.opened(modelData)
        onPointerMoved: (x, y) => grid.pointerAt(tile, x, y, index)
        // The current tile wears the current row's mark (Open.qml, the list's highlight), turned to stand: the
        // light starts at the icon and fades down, a faint accent hairline holds it, and a short accent rail
        // under the name does what the row's rail does at its left edge. Kept still while the icon lifts, the
        // same footprint for every tile, including when a name wraps to two lines.
        Rectangle {
            z: -1
            anchors.fill: parent
            anchors.margins: Style.stepHair
            radius: Style.tileRadius
            visible: tile.current
            gradient: Gradient {
                GradientStop { position: 0; color: Theme.accentTint(Style.fillSelected) }
                GradientStop { position: 0.58; color: Theme.accentTint(Style.fillField) }
                GradientStop { position: 1; color: Theme.tint(Style.fillField) }
            }
            border.width: Style.hairline
            border.color: Theme.accentTint(Style.lineHair)
            Rectangle {
                anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: Style.stepTight }
                width: Style.stepRegion; height: Style.hairline * 2; radius: Style.hairline
                color: Theme.accent
            }
        }
        Item {
            id: face
            anchors.horizontalCenter: parent.horizontalCenter
            y: Style.stepTight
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
            // One line, so every caption sits on the same baseline. A name too long for it first drops a leading
            // maker's word that the rest still names ("Google Chrome" is Chrome here); only then is it cut short.
            // The full name stays the tile's accessible name and what search matches.
            text: { captionMetrics.font; return grid.caption(tile.modelData.title ?? "", width, captionMetrics); }
            font.pixelSize: Style.caption
            color: tile.current ? Theme.foreground : Theme.tint(1 - Style.lineHair)
            elide: Text.ElideRight
            FontMetrics { id: captionMetrics; font: caption.font }
        }
    }
}
