// A page taller than its room, moved by the wheel, two fingers on the touchpad or one on the screen (Travel.qml).
// Nothing scrolls by itself, but for bringing the field being typed into back into view. The page runs to the
// window's edge, and its last line rests <foot> above it.
import QtQuick
import "../Look"

Item {
    id: scroller
    default property alias content: inner.data
    property real offset: 0
    property real foot: Style.stepRegionWide
    readonly property real room: Math.max(0, inner.childrenRect.y + inner.childrenRect.height + foot - height)
    signal moved()                           // by hand
    clip: true
    // Drawing on the CPU (a VM), clip does not hold an icon (a Shape) back: drawn through a layer, it does.
    layer.enabled: GraphicsInfo.api === GraphicsInfo.Software
    onRoomChanged: offset = Math.min(offset, room)
    // bring <item>: when it is out of sight, above or below, the page moves just far enough to show it.
    function bring(item) {
        if (!item) return;
        const y = item.mapToItem(inner, 0, 0).y, edge = Style.stepBlock;
        if (y - edge < offset) offset = Math.max(0, y - edge);
        else if (y + item.height + edge > offset + height) offset = Math.min(room, y + item.height + edge - height);
    }
    function toTop() { offset = 0; }

    Travel { at: scroller.offset; room: scroller.room; onMoved: to => { scroller.offset = to; scroller.moved(); } }
    Item {
        id: inner
        width: scroller.width
        height: scroller.height
        y: -scroller.offset
    }
}
