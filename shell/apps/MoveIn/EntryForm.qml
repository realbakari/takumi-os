// A list of sources can grow while someone is typing. Keep the focused
// choice or field in view, with the page actions outside the scrolling area.
import QtQuick
import "../Look"
import "../Parts"

Flickable {
    id: form
    default property alias entries: rows.data
    property alias spacing: rows.spacing
    // What it holds stands on the page's own edges. The form reaches a little past them on both sides, for a focused
    // row's ring (Parts/FocusRing.qml), which sits outside the row, and for how far the form has moved.
    readonly property int reach: Style.stepItem
    anchors { fill: parent; leftMargin: -reach; rightMargin: -reach }
    clip: true
    // Drawing on the CPU (a VM), clip does not hold an icon (a Shape) back: drawn through a layer, it does.
    layer.enabled: GraphicsInfo.api === GraphicsInfo.Software
    boundsBehavior: Flickable.StopAtBounds
    contentWidth: width
    readonly property int ringRoom: Style.focusGap + Style.focusWidth
    contentHeight: rows.implicitHeight + ringRoom * 2

    // Into sight, whichever of its rows it is: the one the arrow keys chose. What has the keyboard comes by itself, and
    // stays in sight while the rows above it grow.
    function reveal(item) { if (visible && height > 0) follow.bring(item); }
    Follow { id: follow; view: form }
    onContentHeightChanged: Qt.callLater(follow.look)
    onHeightChanged: Qt.callLater(follow.look)
    onVisibleChanged: if (visible) Qt.callLater(follow.look)
    Fades { view: form }
    // How far it has moved, quietly, in the margin at the right.
    Rectangle {
        parent: form
        visible: form.contentHeight > form.height
        width: Style.stepHair
        height: Math.max(Style.stepGroup, form.visibleArea.heightRatio * form.height)
        x: form.width - width
        y: form.visibleArea.yPosition * form.height
        radius: width / 2
        color: Theme.tint(Style.fillPressed)
    }
    Column {
        id: rows
        x: form.reach
        y: form.ringRoom
        width: form.width - form.reach * 2
    }
}
