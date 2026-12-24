// The background of every screen: the painted sky on the background layer, under everything.
import QtQuick
import Quickshell
import Quickshell.Wayland
import "../Look"

PanelWindow {
    id: backdrop
    property var niri: null
    required property var core
    readonly property var workspace: niri?.activeWorkspace(output) ?? null
    property var poll: null
    property string output: ""
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Background
    WlrLayershell.namespace: "takumi-sky"
    color: Theme.background
    SkyCanvas {
        id: painting
        anchors.fill: parent; niri: backdrop.niri; output: backdrop.output; poll: backdrop.poll
        measured: backdrop.bare
        scaling: backdrop.devicePixelRatio > 0 ? backdrop.devicePixelRatio : 1      // the window knows its true scale; Screen rounds 1.25 up to 2
    }
    // Your work over the Sky (Core/Work.qml): the ground comes up, so the names read on any picture.
    Rectangle {
        anchors.fill: parent
        color: Theme.background
        opacity: !!backdrop.niri && backdrop.niri.overviewOpen && Style.workView ? Style.workDim : 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: Style.enter } }
    }
    // An empty strip shows your day: the Horizon where there is room for it, else the clock over the day's rail (a
    // small or upright screen, or takumi switch horizon off).
    readonly property bool bare: !!workspace && !niri.overviewOpen && !Style.coreTucked && core.openOn !== output
        && !niri.windows.some(w => w.workspace_id === workspace.id)
    readonly property bool wide: Style.skyHorizon && width >= Style.space(900) && painting.dayLine >= Style.space(230) && height - painting.dayLine >= Style.space(210)
    // The compositor keeps takumi-sky in its stationary backdrop, outside
    // pointer hit testing. Give the day its own interactive surface below
    // windows, leaving the wallpaper in place through workspace transitions.
    PanelWindow {
        screen: backdrop.screen
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Bottom
        WlrLayershell.namespace: "takumi-day"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        color: "transparent"
        visible: backdrop.bare || timeline.opacity > 0 || dial.opacity > 0
        mask: Region { item: timeline.shown ? timeline : dial.empty ? dial : null }

        Horizon {
            id: timeline
            anchors.fill: parent
            sky: painting
            shown: backdrop.bare && backdrop.wide && painting.probed
            lineY: painting.dayLine
            sharing: !!backdrop.niri && backdrop.niri.sharing
            core: backdrop.core
            topRoom: Style.coreTop ? Style.coreHeight + Style.stepBlock : 0
            bottomRoom: Style.coreTop ? Style.stepRegion : Style.coreHeight + Style.stepRegionWide
            onOpenToday: { backdrop.core.view = "today"; backdrop.core.openOn = backdrop.output; }
        }
        Daylight {
            id: dial
            sky: painting
            x: Math.round(parent.width * 0.075)
            y: Math.max(Style.coreTop ? Style.coreHeight + Style.stepRegionWide : 0, Math.round(parent.height * 0.13))
            empty: backdrop.bare && !backdrop.wide
                && parent.width >= width * 1.4 && parent.height >= y + height + Style.coreHeight + Style.stepRegionWide
            onOpenToday: { backdrop.core.view = "today"; backdrop.core.openOn = backdrop.output; }
        }
    }
}
