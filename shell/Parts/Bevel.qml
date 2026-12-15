// The edge of a raised control: one hairline, the accent's while it is on or chosen. No wash, no light that
// follows the pointer: a press already scales the control and tints it, which says enough.
// rim: false is the open Core's rule, one mark per control: at rest the control is its fill alone, and the line
// comes only while it is lit, so a lit outline means on or chosen again (docs/design-language.md).
import QtQuick
import "../Look"

Item {
    id: bevel
    property real radius: Style.rowRadius
    property bool down: false
    property bool lit: false               // on, or the selection: the outline takes the accent
    property bool rim: true                // a hairline at rest too; false in the open Core
    readonly property real effectiveRadius: Math.max(0, Math.min(radius, width / 2, height / 2))
    anchors.fill: parent
    Rectangle {
        anchors.fill: parent
        radius: bevel.effectiveRadius
        color: "transparent"
        border.width: Style.hairline
        // Stronger on a light ground, where a 15% line all but vanishes (about 1.3:1).
        border.color: bevel.lit ? Theme.accentTint(bevel.down ? 0.5 : 0.4)
                    : !bevel.rim ? Theme.accentTint(0)
                    : Theme.tint(Theme.mode === "light" ? (bevel.down ? 0.34 : 0.28) : (bevel.down ? 0.18 : 0.15))
        Behavior on border.color { ColorAnimation { duration: Style.recolor } }
    }
}
