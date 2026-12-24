// The files you carry (docs/files.md, "Carrying files"): how many, beside the time. Drag them off onto any folder or
// app; a press lists them. While the screen is shared their names are not said.
import QtQuick
import "../Look"
import "../Parts"

Segment {
    id: seg
    required property var owner            // Core/Rest.qml
    readonly property var carried: owner.core?.carried ?? null
    readonly property var files: carried?.files ?? []
    readonly property string names: files.slice(-3).reverse().map(f => carried.name(f)).join(", ")
        + (files.length > 3 ? " " + Words.tr("and {n} more", { n: files.length - 3 }) : "")
    visible: files.length > 0
    selected: owner.carryOpen
    pad: Style.space(9)
    hint: (owner.niri.sharing ? Words.n(files.length, "{n} file", "{n} files") : names) + " · " + Words.tr("drag off to drop, press to list")
    onHoveredChanged: {
        if (hovered && carried) carried.look();
        if (owner.carryOpen) owner.menuHover(hovered); else owner.hover(seg, hovered);
    }
    onClicked: owner.openCarry(seg)
    Icon { anchors.verticalCenter: parent.verticalCenter; name: seg.files.length === 1 && seg.files[0].kind === "folder" ? "folder" : "doc"; size: Style.restIcon; color: Theme.foreground }
    Label {
        anchors.verticalCenter: parent.verticalCenter
        text: String(seg.files.length)
        font.pixelSize: Style.restText; font.weight: Font.DemiBold; font.features: { "tnum": 1 }
    }
    haul: out.hand
    Carry { id: out; parent: seg; from: seg; owner: seg.owner; paths: seg.files.map(f => f.path) }
}
