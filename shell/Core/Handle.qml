// A floating window's handle combines a three-light control bank, a stable drag grip and a return to the strip.
// Minimise parks the window on the last workspace. The Core keeps its place until it is restored.
// Where the window is comes from niri's event stream (Sources/Niri.qml: layout.tile_pos_in_workspace_view, which
// niri gives only floating windows). Every action goes through takumi window act (commands/window/act). A move is
// sent as you drag, a few times a second, and the bar follows the pointer, not niri, until you let go.
// See docs/the-strip.md, Floating windows.
import QtQuick
import Quickshell
import Quickshell.Wayland
import "../Look"
import "../Parts"

PanelWindow {
    id: win
    required property var niri
    required property var core
    required property string output

    // The window, as niri last said: floating, focused, on this screen's workspace in view.
    readonly property var target: {
        const ws = niri.activeWorkspace(output);
        if (!ws) return null;
        const w = niri.windows.find(x => x.id === niri.focusedWindowId);
        return w && w.is_floating && w.workspace_id === ws.id && w.layout?.tile_pos_in_workspace_view ? w : null;
    }
    property var held: null                      // the window it shows, kept while the bar fades out
    onTargetChanged: if (target) held = target
    readonly property var w: target ?? held
    readonly property bool shown: target !== null && !niri.overviewOpen && core.openOn === "" && !core.fullScreen
    readonly property var pos: w?.layout?.tile_pos_in_workspace_view ?? [0, 0]
    readonly property var tile: w?.layout?.tile_size ?? [0, 0]
    readonly property var size: w?.layout?.window_size ?? [0, 0]
    // Filled: niri's maximize-to-edges, the window as large as the screen. The control then puts it back.
    readonly property bool filled: tile[0] >= width - 1 && tile[1] >= height - 1

    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    visible: shown || bar.opacity > 0
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "takumi-handle"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    mask: Region { item: bar }

    // The app's name, as the strip says it (Takumi's own word for foot; a Takumi window by its title).
    readonly property var entry: {
        const id = w?.app_id ?? "";
        if (id === "org.quickshell") return null;
        return id ? (DesktopEntries.byId(id) ?? DesktopEntries.heuristicLookup(id)) : null;
    }
    readonly property string appName: {
        const id = w?.app_id ?? "";
        if (id === "foot" || id === "footclient") return Words.tr("Terminal");
        if (id === "org.quickshell") return w?.title ?? "";
        return entry?.name ?? id;
    }
    // What the reading says: the control under the pointer, else the app and the window's size.
    property string hint: ""
    readonly property string reading: hint !== "" ? hint : appName
    readonly property string sizeWords: size[0] > 0 ? Words.tr("{w} × {h}", { w: Math.round(size[0]), h: Math.round(size[1]) }) : ""

    // Dragging: the bar follows the pointer from where it was; what niri has not been sent yet goes out on a timer.
    property bool dragging: false
    property int dragId: -1
    property point from: Qt.point(0, 0)          // the bar's place when the drag began
    property point sent: Qt.point(0, 0)          // how far niri has been asked to move it in this drag
    property point moved: Qt.point(0, 0)         // how far the pointer has gone
    property bool settling: false                // let go: niri's next reading takes over
    function send() {
        const dx = Math.round(moved.x - sent.x), dy = Math.round(moved.y - sent.y);
        if (!shown || target.id !== dragId || (dx === 0 && dy === 0)) return;
        sent = Qt.point(sent.x + dx, sent.y + dy);
        Quickshell.execDetached(["takumi", "window", "act", "shift", String(w.id), String(dx), String(dy)]);
    }
    Timer { id: pace; interval: Style.handlePace; repeat: true; running: win.dragging; onTriggered: win.send() }
    Timer { id: settle; interval: Style.handleSettle; onTriggered: win.settling = false }
    onPosChanged: if (!dragging) settling = false

    function act(verb) {
        if (!shown) return;
        Quickshell.execDetached(["takumi", "window", "act", verb, String(w.id)]);
    }

    // The bar's place by niri: centred over the window in the gap above it; under it when there is no room above,
    // then beside tall windows before covering their controls. The Core's band (the
    // capsule at the bottom, or the top) is never room: the capsule is drawn over the handle.
    readonly property real band: Style.coreHeight + Style.gap * 2
    readonly property real topLimit: Style.coreTop ? band : Style.gap
    readonly property real bottomLimit: height - (Style.coreTop ? Style.gap : band)
    readonly property bool tall: pos[1] - Style.gap - bar.height < topLimit
        && pos[1] + tile[1] + Style.gap + bar.height > bottomLimit
    readonly property real restX: {
        const leftGap = pos[0], rightGap = width - pos[0] - tile[0];
        if (tall && Math.max(leftGap, rightGap) >= bar.width + Style.gap * 2)
            return leftGap > rightGap ? pos[0] - bar.width - Style.gap : pos[0] + tile[0] + Style.gap;
        return Math.max(Style.gap, Math.min(width - bar.width - Style.gap, pos[0] + (tile[0] - bar.width) / 2));
    }
    readonly property real restY: {
        const above = pos[1] - Style.gap - bar.height, below = pos[1] + tile[1] + Style.gap;
        if (above >= topLimit) return above;
        if (below + bar.height <= bottomLimit) return below;
        return Math.max(topLimit, Math.min(bottomLimit - bar.height, pos[1] + Style.gap));
    }

    Rectangle {
        id: bar
        x: win.dragging || win.settling ? win.from.x + win.moved.x : win.restX
        y: win.dragging || win.settling ? win.from.y + win.moved.y : win.restY
        width: row.implicitWidth + Style.stepItem * 2
        height: Style.handleHeight
        enabled: win.shown
        radius: height / 2
        color: Theme.withAlpha(Theme.surface, Style.coreFillOpen)
        border.width: Style.hairline; border.color: win.dragging ? Theme.accentTint(Style.rimLit) : Theme.tint(Style.rimTop)
        Behavior on border.color { ColorAnimation { duration: Style.recolor } }
        Rectangle {
            anchors.fill: parent; anchors.margins: Style.hairline
            radius: height / 2
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: Theme.tint(Style.fillField) }
                GradientStop { position: 1; color: Theme.accentTint(Style.fillSelected) }
            }
        }
        Elevation { anchors.fill: parent; radius: parent.radius; level: 8; z: -1 }
        // It explains a change of focus, so the fade stays with reduced motion; it does not travel to its place:
        // the window does not wait for it.
        opacity: win.shown ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: win.shown ? Style.calmFade : Style.fade; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.easeOut } }

        Accessible.role: Accessible.ToolBar
        Accessible.name: Words.tr("{app} window", { app: win.appName })

        // The grip: the whole bar, under the controls. A press that does not move does nothing.
        DragHandler {
            id: grip
            target: null
            cursorShape: active ? Qt.ClosedHandCursor : Qt.OpenHandCursor
            onActiveChanged: {
                if (active) {
                    win.dragId = win.target?.id ?? -1;
                    win.from = Qt.point(bar.x, bar.y);
                    win.sent = Qt.point(0, 0); win.moved = Qt.point(0, 0);
                    win.dragging = true;
                } else {
                    win.send();
                    win.dragging = false;
                    win.settling = win.dragId === win.target?.id; settle.restart();
                }
            }
            onTranslationChanged: if (active) win.moved = Qt.point(activeTranslation.x, activeTranslation.y)
        }

        // Each light has a visible symbol as well as its own colour, including at rest.
        Row {
            id: row
            anchors.centerIn: parent
            spacing: Style.stepSnug

            Row {
                id: lights
                anchors.verticalCenter: parent.verticalCenter
                spacing: Style.handleLightGap
                leftPadding: Style.stepTight
                component Light: Rectangle {
                    id: light
                    property color ink
                    property string glyph: ""
                    property string word: ""
                    // What it put in the reading, so it takes back its own words even after they changed under the
                    // pointer (green says "Back to its size" once the window fills), and says the new ones at once.
                    property string said: ""
                    onWordChanged: if (said !== "" && win.hint === said) { said = Words.tr(word); win.hint = said; }
                    signal pressed()
                    anchors.verticalCenter: parent ? parent.verticalCenter : undefined
                    width: Style.handleLight; height: width; radius: Style.stepSnug
                    color: Theme.withAlpha(ink, lightArea.pressed ? Style.rimLit : lightArea.containsMouse ? Style.rimTop : Style.fillTileOn)
                    border.width: Style.hairline; border.color: Theme.withAlpha(ink, lightArea.containsMouse ? Style.rimLit : Style.rimTop)
                    Behavior on color { ColorAnimation { duration: Style.recolor } }
                    scale: lightArea.pressed ? Style.press : 1
                    Behavior on scale { NumberAnimation { duration: Style.quick; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.easeOut } }
                    Accessible.role: Accessible.Button
                    Accessible.name: Words.tr(word)
                    Accessible.onPressAction: light.pressed()
                    Icon {
                        anchors.centerIn: parent
                        name: light.glyph
                        size: Style.handleLightMark
                        color: Theme.foreground
                    }
                    MouseArea {
                        id: lightArea
                        anchors.fill: parent; anchors.margins: -Style.stepHair
                        hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onContainsMouseChanged: {
                            if (containsMouse) { light.said = Words.tr(light.word); win.hint = light.said; }
                            else { if (win.hint === light.said) win.hint = ""; light.said = ""; }
                        }
                        onClicked: light.pressed()
                    }
                }
                Light { ink: Theme.red; glyph: "cross"; word: "Close"; onPressed: win.act("close") }
                Light { ink: Theme.yellow; glyph: "minus"; word: "Minimise"; onPressed: win.act("minimise") }
                Light { ink: Theme.green; glyph: win.filled ? "unfill" : "fill"; word: win.filled ? "Back to its size" : "Fill the screen"; onPressed: win.act("fill") }
            }

            // The reading: its name and its size, or what the control under the pointer does. It keeps the width of
            // its longest words, so a hover never moves the controls out from under the pointer.
            Item {
                id: gripWords
                readonly property real available: win.width - Style.gap * 2 - Style.stepItem * 2
                                                 - lights.width - toStrip.width - row.spacing * 2
                // Only the resting words determine geometry. Hints never shift a control under the pointer.
                width: Math.max(0, Math.min(available, Style.handleWords, Math.max(
                    Math.ceil(longest.advanceWidth), Math.ceil(nameMeasure.advanceWidth) + sizeLabel.implicitWidth + Style.stepGroup)))
                height: bar.height
                TextMetrics { id: nameMeasure; font.family: Style.uiFamily; font.pixelSize: Style.caption; font.weight: Font.DemiBold; text: win.appName }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: win.dragging ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                    onDoubleClicked: win.act("fill")
                }
                TextMetrics { id: longest; font.family: Style.uiFamily; font.pixelSize: Style.caption; text: Words.tr("Put back on the strip") }
                Row {
                    id: readingRow
                    anchors.centerIn: parent
                    spacing: Style.stepSnug
                    Label {
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.min(implicitWidth, gripWords.width - (sizeLabel.visible ? sizeLabel.implicitWidth + Style.stepSnug : 0))
                        elide: Text.ElideRight
                        text: win.reading
                        font.pixelSize: Style.caption
                        font.weight: Font.DemiBold
                    }
                    Label {
                        id: sizeLabel
                        anchors.verticalCenter: parent.verticalCenter
                        visible: win.hint === "" && text !== "" && gripWords.width > implicitWidth + Style.iconSlot
                        text: win.sizeWords
                        font.family: Style.monoFamily
                        font.pixelSize: Style.micro
                        color: Theme.tint(Style.textDim)
                    }
                }
            }

            Pressable {
                id: toStrip
                anchors.verticalCenter: parent.verticalCenter
                width: Style.handleControl; height: Style.handleControl
                radius: height / 2
                accessibleName: Words.tr("Put back on the strip")
                onHoveredChanged: win.hint = hovered ? Words.tr("Put back on the strip") : (win.hint === Words.tr("Put back on the strip") ? "" : win.hint)
                onClicked: win.act("tile")
                Icon {
                    anchors.centerIn: parent
                    name: "strip"
                    size: Style.iconSmall
                    color: toStrip.hovered ? Theme.foreground : Theme.withAlpha(Theme.foreground, Style.textDim)
                }
            }
        }
    }
}
