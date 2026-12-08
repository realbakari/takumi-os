// The handle of a floating window: a narrow bar in the gap above the window you are in, when it floats. At its left
// the three lights a Mac window has (close, minimise, fill the screen and back), in the theme's red, yellow and
// green; then what the window is and its size; then putting it back on the strip. Drag the bar to move the window
// anywhere. Minimise has no niri action of its own: takumi window act minimise parks the window on the empty
// workspace at the end of its screen, and the capsule shows it waiting (Core/Rest.qml). Only the window
// you are in has one, so the desktop stays quiet; a click on another floating window brings its own. While you
// hover a control the reading says what it will do, so no tooltip is needed. The lights are the one place colour is
// used: chosen to be read at a glance as a Mac's are, and the theme's own, so they sit in every palette.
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
    property point from: Qt.point(0, 0)          // the bar's place when the drag began
    property point sent: Qt.point(0, 0)          // how far niri has been asked to move it in this drag
    property point moved: Qt.point(0, 0)         // how far the pointer has gone
    property bool settling: false                // let go: niri's next reading takes over
    function send() {
        const dx = Math.round(moved.x - sent.x), dy = Math.round(moved.y - sent.y);
        if (!w || (dx === 0 && dy === 0)) return;
        sent = Qt.point(sent.x + dx, sent.y + dy);
        Quickshell.execDetached(["takumi", "window", "act", "shift", String(w.id), String(dx), String(dy)]);
    }
    Timer { id: pace; interval: Style.handlePace; repeat: true; running: win.dragging; onTriggered: win.send() }
    Timer { id: settle; interval: Style.handleSettle; onTriggered: win.settling = false }
    onPosChanged: if (!dragging) settling = false

    function act(verb) {
        if (!w) return;
        Quickshell.execDetached(["takumi", "window", "act", verb, String(w.id)]);
    }

    // The bar's place by niri: centred over the window in the gap above it; under it when there is no room above,
    // and inside its top edge when there is no room either side (a tall or filled window). The Core's band (the
    // capsule at the bottom, or the top) is never room: the capsule is drawn over the handle.
    readonly property real band: Style.coreHeight + Style.gap * 2
    readonly property real topLimit: Style.coreTop ? band : Style.gap
    readonly property real bottomLimit: height - (Style.coreTop ? Style.gap : band)
    readonly property real restX: Math.max(Style.gap, Math.min(width - bar.width - Style.gap, pos[0] + (tile[0] - bar.width) / 2))
    readonly property real restY: {
        const above = pos[1] - Style.gap - bar.height, below = pos[1] + tile[1] + Style.gap;
        if (above >= topLimit) return above;
        if (below + bar.height <= bottomLimit) return below;
        return Math.max(topLimit, pos[1] + Style.gap);
    }

    Rectangle {
        id: bar
        x: win.dragging || win.settling ? win.from.x + win.moved.x : win.restX
        y: win.dragging || win.settling ? win.from.y + win.moved.y : win.restY
        width: row.implicitWidth + Style.stepItem * 2
        height: Style.handleHeight
        radius: height / 2
        color: Theme.withAlpha(Theme.surface, Style.coreFillOpen)
        border.width: Style.hairline; border.color: Theme.tint(Style.lineHair)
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
                    win.from = Qt.point(bar.x, bar.y);
                    win.sent = Qt.point(0, 0); win.moved = Qt.point(0, 0);
                    win.dragging = true;
                } else {
                    win.send();
                    win.dragging = false;
                    win.settling = true; settle.restart();
                }
            }
            onTranslationChanged: if (active) win.moved = Qt.point(translation.x, translation.y)
        }

        // At its left the three lights, as a window's own on a Mac: close, minimise, fill the screen, each in the
        // theme's own red, yellow and green. Their marks show only while the pointer is over the three, so at rest
        // they are three quiet points. Then what the window is, then putting it back on the strip.
        Row {
            id: row
            anchors.centerIn: parent
            spacing: Style.stepSnug

            Row {
                id: lights
                anchors.verticalCenter: parent.verticalCenter
                spacing: Style.handleLightGap
                leftPadding: Style.stepTight
                HoverHandler { id: overLights }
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
                    width: Style.handleLight; height: width; radius: width / 2
                    color: lightArea.pressed ? Qt.darker(ink, 1.25) : ink
                    border.width: Style.hairline; border.color: Qt.darker(ink, 1.4)
                    scale: lightArea.pressed ? Style.press : 1
                    Behavior on scale { NumberAnimation { duration: Style.quick; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.easeOut } }
                    Accessible.role: Accessible.Button
                    Accessible.name: Words.tr(word)
                    Accessible.onPressAction: light.pressed()
                    Icon {
                        anchors.centerIn: parent
                        name: light.glyph
                        size: Style.handleLightMark
                        color: Theme.withAlpha(Theme.background, Style.textDim)
                        opacity: overLights.hovered ? 1 : 0
                        Behavior on opacity { NumberAnimation { duration: Style.recolor } }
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
                width: Math.min(Style.handleWords, Math.max(readingRow.implicitWidth, longest.advanceWidth)) + Style.stepSnug
                height: bar.height
                TextMetrics { id: longest; font.family: Style.uiFamily; font.pixelSize: Style.caption; text: Words.tr("Put back on the strip") }
                Row {
                    id: readingRow
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: Style.stepSnug
                    Label {
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.min(implicitWidth, Style.handleWords - (sizeLabel.visible ? sizeLabel.implicitWidth + Style.stepSnug : 0))
                        elide: Text.ElideRight
                        text: win.reading
                        font.pixelSize: Style.caption
                        color: win.hint !== "" ? Theme.foreground : Theme.withAlpha(Theme.foreground, Style.textDim)
                    }
                    Label {
                        id: sizeLabel
                        anchors.verticalCenter: parent.verticalCenter
                        visible: win.hint === "" && text !== ""
                        text: win.sizeWords
                        font.family: Style.monoFamily
                        font.pixelSize: Style.micro
                        color: Theme.withAlpha(Theme.foreground, Style.textFaint)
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
