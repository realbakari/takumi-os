// The desktop's goodbye. Restart, Shut down and Log out (takumi power restart, off, logout) close the apps, then
// ask the shell for it (qs ipc call core farewell): over every screen, the boot splash's picture comes back the way
// the login screen's leave() brings it (Parts/Arrival.qml: the night, the tile, the line, by opacity alone, so
// Reduce Motion keeps all of it), and holds while the command asks logind. When logind says no, the command calls
// core stay: the picture lifts and the Core says why. Mapped only while the picture shows. See docs/boot.md.
import QtQuick
import Quickshell
import Quickshell.Wayland
import "../Look"
import "../Parts"

PanelWindow {
    id: win
    property bool going: false             // shell.qml: a farewell asked for and not lifted
    property string how: ""                // "restart", "off" or "logout": the word under the horizon
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    visible: going || picture.leaving
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "takumi-farewell"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    // The picture is placed from the window's size, so it starts once the window is on screen at its size.
    function begin() {
        if (!going || picture.leaving || !backingWindowVisible || picture.width <= 0 || picture.height <= 0) return;
        picture.leave();
    }
    onGoingChanged: going ? begin() : picture.stay()
    onBackingWindowVisibleChanged: begin()

    Item { id: landing; visible: false }   // Arrival lands its tile on an emblem; leaving, it never does
    Arrival {
        id: picture
        anchors.fill: parent
        target: landing
        done: true
        saying: win.how === "restart" ? Words.tr("Restarting") : win.how === "off" ? Words.tr("Shutting down")
            : win.how === "logout" ? Words.tr("Logging out") : ""
        onWidthChanged: win.begin()
        onHeightChanged: win.begin()
    }
}
