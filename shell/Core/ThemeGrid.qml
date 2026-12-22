// The theme gallery in the Palette: up to three columns of 16:9 previews. Arrow keys or the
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
    readonly property int columns: Math.max(1, Math.min(Style.themeColumns, Math.floor(width / Style.space(138))))
    readonly property int pictureHeight: Math.max(1, Math.round((cellWidth - 2 * Style.stepItem) * 9 / 16))
    signal chosen(var row)
    signal previewRequested(string slug)

    function page(direction) {
        if (!count) return;
        const rows = Math.max(1, Math.floor(height / cellHeight));
        currentIndex = Math.max(0, Math.min(count - 1, currentIndex + direction * rows * columns));
    }

    cacheBuffer: 2 * cellHeight
    cellWidth: Math.max(1, Math.floor(width / columns))
    cellHeight: pictureHeight + 2 * Style.stepItem + Style.stepSnug + Math.ceil(Style.caption * 1.45)
    model: themes
    clip: true
    boundsBehavior: Flickable.StopAtBounds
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
    onVisibleChanged: { if (!visible) { previewRest.stop(); return; } previewRest.restart(); showCurrent(); }
    onModelChanged: {
        if (!themes.length) { currentIndex = -1; previewRest.stop(); if (visible) Theme.endPreview(); return; }
        // Opening Appearance should not preview the first alphabetical theme.
        const active = themes.findIndex(r => r.id === "theme:" + Theme.name);
        currentIndex = Math.max(0, active);
        // The gallery opens with the theme in use in view, not at the top of the alphabet.
        showCurrent();
        // Filtering can replace the selected card without changing its index.
        if (visible) previewRest.restart();
    }
    // The selected card in view once the cards are laid out: the model and the gallery's height arrive together
    // as the Core opens, so this waits for the next turn of the event loop, and again when the height settles.
    function showCurrent() { Qt.callLater(() => { if (grid.currentIndex >= 0 && grid.height > 0) grid.positionViewAtIndex(grid.currentIndex, GridView.Contain); }); }
    onHeightChanged: if (!moving) showCurrent()
    onChosen: previewRest.stop()
    Timer {
        id: previewRest
        interval: Style.previewDwell
        onTriggered: {
            const r = grid.themes[grid.currentIndex];
            if (!grid.visible || !r || !String(r.id).startsWith("theme:")) return;
            const slug = String(r.id).slice(6);
            if (slug === Theme.name && !Theme.previewingPhase) Theme.endPreview();
            else grid.previewRequested(slug);
        }
    }

    delegate: Pressable {
        id: card
        required property var modelData
        required property int index
        readonly property bool current: index === grid.currentIndex
        readonly property string slug: String(modelData.id ?? "").replace(/^theme:/, "")
        readonly property string cleanTitle: modelData.name ?? String(modelData.title ?? "").replace(/^Theme /, "")
        readonly property bool inUse: slug === Theme.name
        readonly property string previewPath: modelData.preview ?? ""
        readonly property var sw: modelData.swatch ?? []

        width: grid.cellWidth; height: grid.cellHeight
        radius: Style.tileRadius
        accessibleName: cleanTitle + (inUse ? ", " + Words.tr("In use") : "")
        Accessible.selected: current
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
            radius: thumb.radius > 0 ? thumb.radius + Style.stepHair + Style.hairline : 0
            color: "transparent"
            visible: card.current
            border.width: Style.stepHair; border.color: Theme.accent
        }

        // The picture: the theme's sky (sample.png), else its colours as a sky would wear them.
        // A ClippingRectangle, not clip: a Rectangle's clip cuts to its square bounds, so a picture would show at
        // the corners; this one cuts to its curve. Its hairline is drawn over the picture, last. A ClippingRectangle
        // is a shader, which draws nothing without a GPU: there the picture goes in a plain clipped rectangle with
        // square corners, and the ring and the hairline square with it.
        Item {
            id: thumb
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: Style.stepItem }
            height: grid.pictureHeight
            readonly property bool shaded: GraphicsInfo.api !== GraphicsInfo.Software
            readonly property real radius: shaded ? Style.slotRadius : 0
            readonly property color ground: card.sw.length > 0 ? card.sw[0] : Theme.background
            ClippingRectangle { id: rounded; anchors.fill: parent; visible: thumb.shaded; radius: thumb.radius; color: thumb.ground }
            Rectangle { id: square; anchors.fill: parent; visible: !thumb.shaded; clip: true; color: thumb.ground }
            Item {
                parent: thumb.shaded ? rounded.contentItem : square   // in it, not over it: only what is in it is cut
                anchors.fill: parent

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
                // A miniature window uses this theme's actual surface, text and accent,
                // even for a custom theme that did not provide a sample picture.
                Rectangle {
                    id: sample
                    visible: card.sw.length >= 4
                    anchors.centerIn: parent
                    width: Math.round(parent.width * 0.56); height: Math.round(parent.height * 0.58)
                    radius: Style.stepSnug
                    color: card.sw[0] ?? Theme.background
                    border.width: Style.hairline
                    border.color: Theme.withAlpha(ink, 0.18)
                    readonly property color ink: card.sw[3] ?? Theme.foreground
                    readonly property color mark: card.sw[2] ?? Theme.accent
                    readonly property int inset: Math.max(2, Math.round(width * 0.048))
                    Rectangle {
                        anchors { top: parent.top; left: parent.left; bottom: parent.bottom; margins: Style.hairline }
                        width: Math.round(parent.width * 0.31)
                        topLeftRadius: parent.radius - Style.hairline
                        bottomLeftRadius: topLeftRadius
                        color: card.sw[1] ?? Theme.surface
                        Column {
                            anchors { left: parent.left; right: parent.right; top: parent.top; margins: sample.inset }
                            spacing: sample.inset
                            Rectangle { width: parent.width; height: sample.inset * 2; radius: height / 3; color: sample.mark }
                            Repeater {
                                model: 2
                                delegate: Rectangle {
                                    width: parent.width; height: Math.max(1, Math.round(sample.inset / 2))
                                    radius: height / 2; color: Theme.withAlpha(sample.ink, 0.24)
                                }
                            }
                        }
                    }
                    Column {
                        x: Math.round(sample.width * 0.4); y: sample.inset * 2
                        spacing: sample.inset
                        Repeater {
                            model: [0.30, 0.50, 0.42, 0.46, 0.25]
                            delegate: Rectangle {
                                required property int index
                                required property real modelData
                                width: Math.round(sample.width * modelData); height: Math.max(1, Math.round(sample.inset * 0.67))
                                radius: height / 2
                                color: Theme.withAlpha(sample.ink, index === 0 ? 0.86 : 0.28)
                            }
                        }
                    }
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
                font.weight: Font.Normal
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
                    width: Math.min(implicitWidth, thumb.width * 0.45)
                    text: Words.tr("In use")
                    font.pixelSize: Style.caption
                    font.weight: Font.Normal
                    dim: Style.textDim
                }
                Row {   // its colours, as it defines them
                    visible: !card.inUse && thumb.width >= name.implicitWidth + implicitWidth + Style.stepItem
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
