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
    property bool entering: false          // the Core just opened: tiles rise in after the field
    signal opened(var app)

    cellWidth: Math.max(1, Math.floor(width / columns))
    cellHeight: Style.appCell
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
        // Keep the selection still while its icon lifts. Give adjacent tiles the same footprint,
        // including when a name wraps to two lines.
        Rectangle {
            z: -1
            anchors.fill: parent
            anchors.margins: Style.stepHair
            radius: Style.tileRadius
            color: tile.current ? Theme.accentTint(Style.fillSelected) : Theme.tint(Style.fillHover)
            visible: tile.current || tile.hovered
            border.width: Style.hairline
            border.color: tile.current ? Theme.accentTint(Style.rimLit) : Theme.tint(Style.lineHair)
        }
        opacity: 1
        transform: Translate { id: rise }
        Component.onCompleted: if (grid.entering && !Style.reduceMotion && index < 12) { opacity = 0; rise.y = Style.coreTop ? -Style.space(6) : Style.space(6); appear.start(); }
        SequentialAnimation {
            id: appear
            PauseAnimation { duration: tile.index * Style.stagger * 0.6 }
            ParallelAnimation {
                NumberAnimation { target: tile; property: "opacity"; to: 1; duration: Style.enter; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.easeOut }
                NumberAnimation { target: rise; property: "y"; to: 0; duration: Style.enter * 1.4; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.easeOut }
            }
        }

        Item {
            id: face
            anchors.horizontalCenter: parent.horizontalCenter
            y: grid.cellHeight < Style.appCell ? Style.stepTight : Style.stepItem
            width: Math.max(1, Math.min(Style.appIcon + Style.stepItem, tile.width - Style.stepGroup)); height: width
            // Translate only the art. The caption and hit area stay put and Pressable scales the whole tile once.
            transform: Translate {
                y: tile.hovered && !tile.pressed && !Style.reduceMotion ? -Style.stepHair : 0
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
            anchors { top: face.bottom; topMargin: grid.cellHeight < Style.appCell ? Style.stepHair : Style.stepSnug; horizontalCenter: parent.horizontalCenter }
            width: Math.max(0, parent.width - Style.space(10))
            horizontalAlignment: Text.AlignHCenter
            text: tile.modelData.title ?? ""
            font.pixelSize: Style.caption
            color: tile.current || tile.hovered ? Theme.foreground : Theme.tint(1 - Style.lineHair)
            wrapMode: Text.Wrap; maximumLineCount: 2; lineHeight: 1.08   // clean two-line spacing without crowding
            elide: Text.ElideRight
        }
    }
}
