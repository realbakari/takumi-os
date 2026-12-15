// What is taller than its room scrolls under the wheel or two fingers on the touchpad, and stops at its ends.
// Nothing scrolls by itself, but for bringing the field being typed into back into view.
import QtQuick
import "../Look"

Item {
    id: scroller
    default property alias content: inner.data
    property real offset: 0
    property real foot: Style.stepBlock      // room left under the last thing when it scrolls
    readonly property real room: Math.max(0, inner.childrenRect.y + inner.childrenRect.height + foot - height)
    clip: true
    onRoomChanged: offset = Math.min(offset, room)
    // bring <item>: when it is out of sight, above or below, the page moves just far enough to show it.
    function bring(item) {
        if (!item) return;
        const y = item.mapToItem(inner, 0, 0).y, edge = Style.stepBlock;
        if (y - edge < offset) offset = Math.max(0, y - edge);
        else if (y + item.height + edge > offset + height) offset = Math.min(room, y + item.height + edge - height);
    }
    function toTop() { offset = 0; }

    Item {
        id: inner
        width: scroller.width
        height: scroller.height
        y: -scroller.offset
    }
    // Only what has somewhere to go takes the wheel: a page that fits leaves it to the page it sits in.
    WheelHandler {
        enabled: scroller.room > 0
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: event => {
            const d = event.pixelDelta.y !== 0 ? event.pixelDelta.y : event.angleDelta.y / 2;
            scroller.offset = Math.max(0, Math.min(scroller.room, scroller.offset - d));
        }
    }
}
