// A page taller than the window scrolls under the wheel or two fingers on the touchpad, and stops at its ends.
// Nothing scrolls by itself.
import QtQuick
import "../Look"

Item {
    id: scroller
    default property alias content: inner.data
    property real offset: 0
    readonly property real room: Math.max(0, inner.childrenRect.y + inner.childrenRect.height + Sizes.pad - height)
    clip: true
    // Drawing on the CPU (a VM), clip does not hold an icon (a Shape) back: drawn through a layer, it does.
    layer.enabled: GraphicsInfo.api === GraphicsInfo.Software
    onRoomChanged: offset = Math.min(offset, room)

    Item {
        id: inner
        width: scroller.width
        height: scroller.height
        y: -scroller.offset
    }
    WheelHandler {
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: event => {
            const d = event.pixelDelta.y !== 0 ? event.pixelDelta.y : event.angleDelta.y / 2;
            scroller.offset = Math.max(0, Math.min(scroller.room, scroller.offset - d));
        }
    }
}
