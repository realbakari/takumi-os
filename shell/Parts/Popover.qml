// The one menu card for anything that opens over an app from a button or the pointer: the surface, a hairline,
// the shadow of something lifted (Elevation, level 16) and one radius (Style.menuRadius), concentric with the
// rows inside at its padding (Style.menuPad, rows at Style.slotRadius). It grows from its trigger: set
// transformOrigin to the corner nearest the button or the pointer. Opening takes Style.enter from popFrom, never
// from 0; closing is quicker. instant shows it at once, for menus opened from the keys. With Reduce Motion it only
// fades. A press inside stays inside, and never reaches what is under it.
import QtQuick
import "../Look"

Item {
    id: pop
    property bool open: false
    property bool instant: false
    default property alias content: inner.data
    visible: opacity > 0
    opacity: open ? 1 : 0
    scale: open || Style.reduceMotion ? 1 : Style.popFrom
    transformOrigin: Item.TopLeft
    Behavior on opacity { id: popFade; enabled: !pop.instant; NumberAnimation { duration: popFade.targetValue > 0 ? Style.calmFade : Style.fade } }
    Behavior on scale { id: popGrow
        enabled: !pop.instant
        NumberAnimation { duration: popGrow.targetValue === 1 ? Style.enter : Style.exit; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.easeOut }
    }
    Elevation { anchors.fill: parent; level: 16; radius: Style.menuRadius }
    Rectangle {
        anchors.fill: parent
        radius: Style.menuRadius
        color: Theme.surface
        border.width: Style.hairline
        border.color: Theme.tint(Style.lineHair)
    }
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }
    Item { id: inner; anchors.fill: parent }
}
