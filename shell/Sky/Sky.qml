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
    Daylight {
        photo: painting.probed && painting.targetWallpaper !== ""
        x: Math.round(parent.width * 0.075)
        y: Math.max(Style.coreTop ? Style.coreHeight + Style.stepRegionWide : 0, Math.round(parent.height * 0.13))
        empty: !!sky.workspace && !sky.niri.overviewOpen && !Style.coreTucked && sky.core.openOn !== sky.output
            && parent.width >= width * 1.4 && parent.height >= y + height + Style.coreHeight + Style.stepRegionWide
            && !sky.niri.windows.some(w => w.workspace_id === sky.workspace.id)
        onOpenToday: { sky.core.view = "today"; sky.core.openOn = sky.output; }
    }
}
