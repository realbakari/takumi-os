// The theme gallery in the Palette: three columns of 16:9 pictures, each the theme's own sky. Arrow keys or the
// pointer show each theme live on the shell and the Sky (both move one selection); Enter or a click uses it.
// One accent on the whole tab: the ring round the picture you are on. Under each picture its name and its four
// colours (background, surface, accent, words), the one fact a theme is; the theme in use says so in words.
// Nothing rises in when the gallery opens: it opens many times a day. See docs/palette.md.
import QtQuick
import Quickshell.Widgets
import "../Look"
import "../Parts"

GridView {
    id: grid
    property var themes: []                // rows from themes provider: { id, title, subtitle, preview, swatch, keywords, run }
    property int columns: Style.themeColumns
    signal chosen(var row)
    signal previewRequested(string slug)

    function page(direction) {
        if (!count) return;
        const rows = Math.max(1, Math.floor(height / cellHeight));
        currentIndex = Math.max(0, Math.min(count - 1, currentIndex + direction * rows * columns));
    }

    cacheBuffer: 2 * cellHeight
    cellWidth: Math.floor(width / columns)
    cellHeight: Style.themeCellH
    model: themes
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    currentIndex: themes.length ? 0 : -1
    keyNavigationEnabled: false
    highlightMoveDuration: Style.quick

    // The pointer takes the selection only when it moves to a card: a card scrolled under a resting pointer by the
    // arrows does not take it back from them.
    property bool byPointer: false
    property real keyedAt: 0
    // The theme on show follows the selection once it rests (Style.previewDwell): a pointer crossing the grid
    // does not recolour the screen at every card it passes.
    onCurrentIndexChanged: {
        if (!byPointer) keyedAt = Date.now();
        byPointer = false;
        previewRest.restart();
    }
    onVisibleChanged: if (!visible) previewRest.stop(); else previewRest.restart()
    onThemesChanged: {
        if (!themes.length) { previewRest.stop(); if (visible) Theme.endPreview(); return; }
        // Filtering can replace the selected card without changing its index.
        if (visible) previewRest.restart();
    }
    onChosen: previewRest.stop()
    Timer {
        id: previewRest
        interval: Style.previewDwell
        onTriggered: { const r = grid.themes[grid.currentIndex]; if (grid.visible && r && String(r.id).startsWith("theme:")) grid.previewRequested(String(r.id).slice(6)); }
    }

    delegate: Pressable {
        id: card
        required property var modelData
        required property int index
        readonly property bool current: index === grid.currentIndex
        readonly property string slug: String(modelData.id ?? "").replace(/^theme:/, "")
        readonly property string cleanTitle: String(modelData.title ?? "").replace(/^Theme /, "")
        readonly property bool inUse: slug === Theme.name
        readonly property string previewPath: modelData.preview ?? ""
        readonly property var sw: modelData.swatch ?? []

        width: grid.cellWidth; height: grid.cellHeight
        radius: Style.tileRadius
        accessibleName: cleanTitle + (inUse ? ", in use" : "")
        selected: false
        color: "transparent"
        onClicked: { previewRest.stop(); grid.chosen(modelData); }
        // The pointer and the arrows share one selection, so the theme on show is always the one Enter applies.
        onHoveredChanged: {
            if (!hovered || index === grid.currentIndex || grid.moving || Date.now() - grid.keyedAt < Style.pointerYield) return;
            grid.byPointer = true;
            grid.currentIndex = index;
        }

        // The ring round the picture you are on: the tab's one accent, concentric with the picture.
        Rectangle {
            anchors { fill: thumb; margins: -Style.stepHair - Style.hairline }
            radius: Style.slotRadius + Style.stepHair + Style.hairline
            color: "transparent"
            visible: card.current
            border.width: Style.stepHair; border.color: Theme.accent
        }

        // The picture: the theme's sky (sample.png), else its colours as a sky would wear them.
        // A ClippingRectangle, not clip: a Rectangle's clip cuts to its square bounds, so a picture would show at
        // the corners; this one cuts to its curve. Its hairline is drawn over the picture, last.
        ClippingRectangle {
            id: thumb
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: Style.stepItem }
            height: Math.round(width * 9 / 16)
            radius: Style.slotRadius
            color: card.sw.length > 0 ? card.sw[0] : Theme.background

            Image {
                id: pic
                anchors.fill: parent
                visible: card.previewPath !== "" && status !== Image.Error
                retainWhileLoading: true
                source: card.previewPath ? "file://" + card.previewPath : ""
                fillMode: Image.PreserveAspectCrop
                sourceSize: Qt.size(Math.round(width * 2), Math.round(height * 2))
                asynchronous: true
            }
            // A theme of your own without a picture: its background over its surface, the accent on the horizon.
            Item {
                anchors.fill: parent
                visible: !pic.visible
                Rectangle {
                    anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                    height: parent.height * 0.4
                    color: card.sw.length > 1 ? card.sw[1] : Theme.surface
                }
                Rectangle {
                    anchors { left: parent.left; right: parent.right; bottom: parent.bottom; bottomMargin: parent.height * 0.4 }
                    height: Style.hairline
                    color: card.sw.length > 2 ? card.sw[2] : Theme.accent
                }
            }
        }

        Rectangle {   // the picture's edge, over it
            anchors.fill: thumb
            radius: thumb.radius
            color: "transparent"
            border.width: Style.hairline; border.color: Theme.tint(Style.lineHair)
        }

        Item {
            anchors { left: thumb.left; right: thumb.right; top: thumb.bottom; topMargin: Style.stepSnug }
            height: name.implicitHeight
            Label {
                id: name
                anchors { left: parent.left; right: tail.left; rightMargin: Style.stepItem }
                elide: Text.ElideRight
                text: card.cleanTitle
                font.pixelSize: Style.caption
                // Colour alone says which is current: a change of weight would change the name's width.
                color: card.current || card.inUse ? Theme.foreground : Theme.withAlpha(Theme.foreground, Style.textDim)
            }
            Row {
                id: tail
                anchors { right: parent.right; verticalCenter: name.verticalCenter }
                spacing: Style.stepSnug
                Label {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: card.inUse
                    text: Words.tr("In use")
                    micro: true
                }
                Row {   // its colours, as it defines them
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: Style.stepHair
                    Repeater {
                        model: card.sw
                        delegate: Rectangle {
                            required property string modelData
                            width: Style.themeChip; height: width; radius: width / 2
                            color: modelData
                            border.width: Style.hairline; border.color: Theme.tint(Style.lineHair)
                        }
                    }
                }
            }
        }
    }
}
