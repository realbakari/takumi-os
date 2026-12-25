// The layer Hands draws on, one per screen (docs/hands.md, "What it shows you"): above every window and the
// Core (the overlay layer), over the whole output, keeping no room for itself (exclusion ignored: layer shell's
// exclusive zone of -1), never taking the keyboard, and with an empty input region, so every press and the
// pointer itself go through to what is under it. It shows this output's items from draw.json (HandsState) and
// is mapped only while it has something to show or is fading the last one out. The drawing is Hands/Drawing.qml;
// its line begins where the Core says your words stand (HandsState.places).
import QtQuick
import Quickshell
import Quickshell.Wayland
import "../Look"

PanelWindow {
    id: win
    required property string output
    property bool covered: false           // the Core is open over it here, for something else

    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "takumi-hands"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    // No input at all: an empty region.
    mask: Region {}
    // Never over the open Core, or over a question that is not Hands' own.
    visible: !covered && (mine.length > 0 || drawing.busy)

    // This screen's items; one with no output named goes to the first screen.
    readonly property var mine: {
        const first = Quickshell.screens.length ? Quickshell.screens[0].name : "";
        return HandsState.shown ? HandsState.items.filter(i => (String(i.output ?? "") || first) === win.output) : [];
    }

    Drawing {
        id: drawing
        anchors.fill: parent
        items: win.mine
        map: HandsState.map
        under: HandsState.places[win.output] ?? null
    }
}
