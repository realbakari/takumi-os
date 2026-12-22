// The one sheet over an app window: a question or a short task that needs the window's attention (the health
// report). The window dims under the shell's scrim (Style.scrim, the Core's), and the card stands in the middle
// on the surface with a hairline and the shadow of something lifted. Modals stay centred: it grows a little from
// the middle (popFrom, Style.enter) as it fades in, and only fades with Reduce Motion. A press on the dim closes
// it (dismissed); the window's own Escape closes it too. Never wider than the window less its margins.
import QtQuick
import "../Look"

Item {
    id: sheet
    property bool open: false
    property real cardWidth: Style.space(460)
    default property alias content: body.data
    signal dismissed()
    visible: opacity > 0
    enabled: open
    opacity: open ? 1 : 0
    Behavior on opacity { id: sheetFade; NumberAnimation { duration: sheetFade.targetValue > 0 ? Style.calmFade : Style.fade } }

    Rectangle { anchors.fill: parent; color: Theme.withAlpha(Theme.background, Style.scrim) }
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onClicked: sheet.dismissed() }

    Item {
        id: card
        anchors.centerIn: parent
        width: Math.min(parent.width - Style.stepRegionWide * 2, sheet.cardWidth)
        height: body.implicitHeight + Style.stepRegion * 2
        scale: sheet.open || Style.reduceMotion ? 1 : Style.popFrom
        Behavior on scale { id: sheetGrow; NumberAnimation { duration: sheetGrow.targetValue === 1 ? Style.enter : Style.exit; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.easeOut } }
        Elevation { anchors.fill: parent; level: 16; radius: Style.coreOpenRadius }
        Rectangle {
            anchors.fill: parent
            radius: Style.coreOpenRadius
            color: Theme.surface
            border.width: Style.hairline
            border.color: Theme.tint(Style.lineHair)
        }
        MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }
        Column {
            id: body
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: Style.stepRegion }
        }
    }
}
