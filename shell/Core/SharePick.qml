// What an app may see when it asks to share the screen (xdg-desktop-portal's ScreenCast, through
// default/portal/core.py): the screens, each as it is now (live, through wlr-screencopy), then the open
// windows by icon, title and app, with niri's Dynamic Cast Target first among them: Choose as you go, an empty
// picture until you pick with the Palette or takumi screen share (docs/sharing.md). One is chosen from the start,
// the screen the Core is on or the window you are in, so Share always has something to share; with more than one allowed, a click adds or takes away, but
// the last stays. Arrows move between them, Space adds one when more are allowed. See docs/approvals.md.
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import "../Look"
import "../Parts"

Column {
    id: pick
    required property var approvals
    required property var niri
    property string screenName: ""              // the screen the Core is on, chosen first
    spacing: Style.space(12)

    readonly property bool screensShown: (approvals.shareTypes & 1) !== 0
    readonly property bool windowsShown: (approvals.shareTypes & 2) !== 0
    readonly property var screens: screensShown ? Quickshell.screens.slice() : []
    readonly property var windows: !windowsShown ? [] : (approvals.shareDynamic !== "" ? [{ id: approvals.shareDynamic, dynamic: true }] : [])
        .concat((niri?.windows ?? []).filter(w => w && w.id !== undefined)
        .slice().sort((a, b) => (b.is_focused ? 1 : 0) - (a.is_focused ? 1 : 0)))
    // Every choice, screens first, as the portal reads them.
    readonly property var choices: screens.map(s => "monitor:" + s.name).concat(windows.map(w => "window:" + w.id))
    property var picked: []
    property int current: 0

    function reset() {
        const own = screens.findIndex(s => s.name === screenName);
        current = screensShown ? Math.max(0, own) : Math.max(0, windows.findIndex(w => !w.dynamic));
        picked = choices.length ? [choices[current]] : [];
    }
    function choose(i) {
        if (i < 0 || i >= choices.length) return;
        current = i;
        const c = choices[i];
        if (!approvals.shareMultiple) { picked = [c]; return; }
        if (picked.includes(c)) { if (picked.length > 1) picked = picked.filter(x => x !== c); }
        else picked = picked.concat([c]);
    }
    // Arrows: along the screens, then down into the windows; on the windows, up and down.
    function move(key) {
        const n = choices.length, ns = screens.length;
        if (!n) return;
        let i = current;
        if (key === Qt.Key_Right) i = Math.min(n - 1, i + 1);
        else if (key === Qt.Key_Left) i = Math.max(0, i - 1);
        else if (key === Qt.Key_Down) i = i < ns ? Math.min(n - 1, ns) : Math.min(n - 1, i + 1);
        else if (key === Qt.Key_Up) i = i <= ns && i >= ns ? Math.max(0, ns - 1) : Math.max(0, i - 1);
        current = i;
        if (!approvals.shareMultiple) picked = [choices[i]];
        if (i >= ns) list.positionViewAtIndex(i - ns, ListView.Contain);
    }
    function add() { choose(current); }
    function label(s) {
        if (/^eDP|^LVDS|^DSI/.test(s.name)) return Words.tr("Built-in screen");
        return s.model || s.name;
    }
    function appName(w) {
        const id = w?.app_id ?? "";
        if (id === "foot" || id === "footclient") return Words.tr("Terminal");
        if (id === "org.quickshell") return "Takumi";
        const e = id ? (DesktopEntries.byId(id) ?? DesktopEntries.heuristicLookup(id)) : null;
        return e?.name ?? id;
    }
    onChoicesChanged: if (!picked.every(c => choices.includes(c)) || !picked.length) reset()
    Connections { target: pick.approvals; function onShareFifoChanged() { if (pick.approvals.shareFifo !== "") pick.reset(); } }

    // The screens, side by side, each its own shape.
    Label { visible: pick.screensShown && pick.windowsShown; text: Words.tr("Screens"); micro: true; dim: Style.textDim }
    Row {
        id: tiles
        visible: pick.screensShown
        spacing: Style.space(8)
        readonly property int count: Math.max(1, pick.screens.length)
        readonly property real tileW: Math.min(Style.space(240), (pick.width - spacing * (count - 1)) / count)
        // Every picture has its own screen's shape, inside the same height, so the names line up.
        readonly property real shape: Math.max(0.4, Math.min(1, Math.max(...pick.screens.map(s => s.height / Math.max(1, s.width)), 0.4)))
        Repeater {
            model: pick.screens
            delegate: Pressable {
                id: tile
                required property var modelData
                required property int index
                readonly property string choice: "monitor:" + modelData.name
                readonly property bool on: pick.picked.includes(choice)
                readonly property bool here: pick.current === index
                width: tiles.tileW
                height: (tiles.tileW - Style.space(12)) * tiles.shape + Style.space(6) + Style.space(8) + name.implicitHeight + Style.space(12)
                radius: Style.tileRadius
                color: pressed ? Theme.tint(Style.fillPressed) : on ? Theme.accentTint(Style.fillSelected) : hovered ? Theme.tint(Style.fillHover) : "transparent"
                accessibleName: pick.label(modelData)
                onClicked: pick.choose(index)
                ClippingRectangle {
                    id: shot
                    anchors { left: parent.left; right: parent.right; margins: Style.space(6) }
                    y: Style.space(6) + ((tiles.tileW - Style.space(12)) * tiles.shape - height) / 2
                    height: width * Math.max(0.4, Math.min(1, tile.modelData.height / Math.max(1, tile.modelData.width)))
                    radius: Style.tileRadius - Style.space(6)
                    color: Theme.tint(Style.fillField)
                    ScreencopyView {
                        anchors.fill: parent
                        captureSource: pick.visible ? tile.modelData : null
                        live: true
                        paintCursor: false
                    }
                }
                Rectangle {   // the chosen one's line, over the picture
                    anchors.fill: shot; anchors.margins: -Style.space(2)
                    radius: shot.radius + Style.space(2)
                    color: "transparent"
                    border.width: tile.on ? 1.5 : tile.here && pick.keysShown ? 1 : 0
                    border.color: tile.on ? Theme.accent : Theme.tint(Style.lineHair * 3)
                }
                Label {
                    id: name
                    anchors { left: shot.left; right: shot.right; bottom: parent.bottom; bottomMargin: Style.space(10) }
                    horizontalAlignment: Text.AlignHCenter
                    text: pick.label(tile.modelData)
                    font.pixelSize: Style.caption
                    font.weight: tile.on ? Font.Medium : Font.Normal
                }
            }
        }
    }

    // The windows, the one you are in first.
    Label { visible: pick.screensShown && pick.windowsShown && pick.windows.length; text: Words.tr("Windows"); micro: true; dim: Style.textDim }
    Label { visible: pick.windowsShown && !pick.windows.some(w => !w.dynamic); text: Words.tr("No windows are open"); dim: Style.textDim; font.pixelSize: Style.caption }
    ListView {
        id: list
        visible: pick.windowsShown && count > 0
        width: pick.width
        height: Math.min(count, pick.screensShown ? 4 : 6) * Style.rowHeightCompact
        clip: true
        interactive: contentHeight > height
        boundsBehavior: Flickable.StopAtBounds
        model: pick.windows
        delegate: Pressable {
            id: row
            required property var modelData
            required property int index
            readonly property int at: pick.screens.length + index
            readonly property string choice: "window:" + modelData.id
            readonly property bool on: pick.picked.includes(choice)
            readonly property bool here: pick.current === at
            width: list.width; height: Style.rowHeightCompact
            radius: Style.slotRadius
            color: pressed ? Theme.tint(Style.fillPressed) : on ? Theme.accentTint(Style.fillSelected) : hovered || (here && pick.keysShown) ? Theme.tint(Style.fillHover) : "transparent"
            accessibleName: modelData.dynamic ? Words.tr("Choose as you go") : (modelData.title || "") + ", " + pick.appName(modelData)
            onClicked: pick.choose(at)
            Rectangle {   // Choose as you go: no app, an empty screen of its own
                visible: !!row.modelData.dynamic
                anchors.fill: icon
                radius: Style.space(6)
                color: Theme.tint(Style.fillField)
                border.width: Style.hairline; border.color: Theme.tint(Style.lineHair)
                Icon { anchors.centerIn: parent; name: "display"; size: Style.space(16); color: Theme.foreground }
            }
            AppIcon {
                id: icon
                visible: !row.modelData.dynamic
                anchors { left: parent.left; leftMargin: Style.space(8); verticalCenter: parent.verticalCenter }
                size: Style.space(24)
                name: pick.appName(row.modelData)
                source: row.modelData.app_id && row.modelData.app_id !== "org.quickshell" ? Quickshell.iconPath(row.modelData.app_id, true) : ""
            }
            Label {
                id: what
                anchors { left: icon.right; leftMargin: Style.space(12); right: who.left; rightMargin: Style.space(12); verticalCenter: parent.verticalCenter }
                text: row.modelData.dynamic ? Words.tr("Choose as you go") : row.modelData.title || pick.appName(row.modelData)
                font.weight: row.on ? Font.Medium : Font.Normal
            }
            Label {
                id: who
                anchors { right: mark.left; rightMargin: Style.space(8); verticalCenter: parent.verticalCenter }
                width: Math.min(implicitWidth, row.width * 0.3)
                text: row.modelData.dynamic ? Words.tr("Starts empty") : pick.appName(row.modelData)
                dim: Style.textDim; font.pixelSize: Style.caption
            }
            Icon {
                id: mark
                anchors { right: parent.right; rightMargin: Style.space(10); verticalCenter: parent.verticalCenter }
                name: "check"; color: Theme.accent
                opacity: row.on ? 1 : 0
            }
        }
    }
    // Rings for the keyboard's place show once an arrow was pressed, not for the pointer.
    property bool keysShown: false
}
