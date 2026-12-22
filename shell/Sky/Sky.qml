// The background of every screen: the painted sky on the background layer, under everything.
import QtQuick
import Quickshell
import Quickshell.Wayland
import "../Look"

PanelWindow {
    id: sky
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
    SkyCanvas { id: painting; anchors.fill: parent; niri: sky.niri; output: sky.output; poll: sky.poll }
    // Your work over the Sky (Core/Work.qml): the ground comes up, so the names read on any picture.
    Rectangle {
        anchors.fill: parent
        color: Theme.background
        opacity: !!sky.niri && sky.niri.overviewOpen && Style.workView ? Style.workDim : 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: Style.enter } }
    }
    // An empty strip shows your day: the Horizon where there is room for it, else the clock over the day's rail (a
    // small or upright screen, or takumi switch horizon off).
    readonly property bool bare: !!workspace && !niri.overviewOpen && !Style.coreTucked && core.openOn !== output
        && !niri.windows.some(w => w.workspace_id === workspace.id)
    readonly property bool wide: Style.skyHorizon && width >= Style.space(960) && painting.dayLine >= Style.space(300) && height - painting.dayLine >= Style.space(270)
    Horizon {
        anchors.fill: parent
        photo: painting.probed && painting.targetWallpaper !== ""
        picture: photo ? painting.targetWallpaper : ""
        pictureScale: painting.pictureScale
        pictureShape: painting.pictureShape
        disc: photo ? null : painting.disc
        shown: sky.bare && sky.wide && painting.probed
        scaling: sky.devicePixelRatio > 0 ? sky.devicePixelRatio : 1
        lineY: painting.dayLine
        sharing: !!sky.niri && sky.niri.sharing
        core: sky.core
        topRoom: Style.coreTop ? Style.coreHeight + Style.stepBlock : 0
        bottomRoom: Style.coreTop ? Style.stepRegion : Style.coreHeight + Style.stepRegionWide
        onOpenToday: { sky.core.view = "today"; sky.core.openOn = sky.output; }
    }
    Daylight {
        photo: painting.probed && painting.targetWallpaper !== ""
        x: Math.round(parent.width * 0.075)
        y: Math.max(Style.coreTop ? Style.coreHeight + Style.stepRegionWide : 0, Math.round(parent.height * 0.13))
        empty: sky.bare && !sky.wide
            && parent.width >= width * 1.4 && parent.height >= y + height + Style.coreHeight + Style.stepRegionWide
        onOpenToday: { sky.core.view = "today"; sky.core.openOn = sky.output; }
    }
}
