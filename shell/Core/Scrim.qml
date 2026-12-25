// The dimming behind the open Core: a full-screen surface on the top layer, under the Core (overlay
// layer) and over windows. A click on it closes the Core. Mapped only while it is open or fading. Typing to Hands
// (Core/HandsFace.qml) dims nothing: what you say is about what you see.
import QtQuick
import Quickshell
import Quickshell.Wayland
import "../Look"

PanelWindow {
    id: win
    required property var core
    required property string output
    readonly property bool open: core.openOn !== "" && core.openOn === output
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    visible: open || shade.opacity > 0
    // What Hands asks is asked about the very button it marks: that stays as light as it was, and yours to press.
    property bool asked: false
    readonly property bool clear: asked || core.view === "hands"
    mask: asked ? through : null
    Region { id: through }
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "takumi-scrim"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    Rectangle {
        id: shade
        anchors.fill: parent
        opacity: win.open && !win.clear ? 1 : 0
        Behavior on opacity { id: scrimFade; NumberAnimation { duration: scrimFade.targetValue > 0 ? Style.enter : Style.exit } }
        // Optical smoke gradient: keeps the upper Sky open while grounding the open Core below.
        gradient: Gradient {
            GradientStop { position: 0.0; color: Theme.withAlpha(Theme.background, Style.scrim * 0.55) }
            GradientStop { position: 0.55; color: Theme.withAlpha(Theme.background, Style.scrim * 0.92) }
            GradientStop { position: 1.0; color: Theme.withAlpha(Theme.background, Style.scrim * 1.25) }
        }
    }
    MouseArea { anchors.fill: parent; onClicked: win.core.close() }
}
