// A list of sources can grow while someone is typing. Keep the focused
// choice or field in view, with the page actions outside the scrolling area.
import QtQuick
import "../Look"

Flickable {
    id: form
    default property alias entries: rows.data
    property alias spacing: rows.spacing
    readonly property Item focused: Window.activeFocusItem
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

    function revealFocus() {
        if (!visible || !focused || height <= 0) return;
        let item = focused;
        while (item && item !== rows) item = item.parent;
        if (!item) return;
        const target = focused instanceof TextInput ? focused.parent : focused;
        const top = target.mapToItem(rows, 0, 0).y + rows.y - ringRoom;
        const bottom = top + target.height + ringRoom * 2;
        if (top < contentY) contentY = top;
        else if (bottom > contentY + height) contentY = Math.max(0, bottom - height);
    }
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
    onFocusedChanged: Qt.callLater(revealFocus)
    onContentHeightChanged: Qt.callLater(revealFocus)
    onHeightChanged: Qt.callLater(revealFocus)
    onVisibleChanged: if (visible) Qt.callLater(revealFocus)
    Column {
        id: rows
        x: form.reach
        y: form.ringRoom
        width: form.width - form.reach * 2
    }
}
