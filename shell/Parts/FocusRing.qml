// Keyboard focus, one look everywhere: a 2 px ring of the accent, 2 px outside the control, its corners grown
// by the gap so they stay concentric. niri rings the focused window the same way, so focus reads alike from a
// window down to a button. Put it inside the control; a parent that clips must leave Style.focusGap of room.
import QtQuick
import "../Look"

Rectangle {
    id: ring
    property Item target: parent
    property bool shown: !!target && target.activeFocus && target.enabled
    // The control's own corner, when it has one (a Rectangle's radius); a circle stays a circle.
    property real targetRadius: target && target.radius !== undefined ? target.radius : 0
    anchors.fill: target
    // On a control filled in the accent the line would touch its own colour: there it stands clear of it.
    readonly property int out: Style.focusGap + (target && target.primary === true ? Style.focusWidth : 0)
    anchors.margins: -out
    radius: targetRadius > 0 ? targetRadius + out : 0
    color: "transparent"
    border.width: Style.focusWidth
    border.color: Theme.accent
    visible: shown
    z: 100
}
