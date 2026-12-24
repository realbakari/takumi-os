// A page taller than its room, moved by the wheel, two fingers on the touchpad or one on the screen (Travel.qml).
// Nothing scrolls by itself, but for what takes the keyboard, which comes into sight (Follow.qml). The page runs to the
// window's edge, where it fades while it goes on, and its last line rests <foot> above it.
import QtQuick
import QtQuick.Window
import "../Look"

Item {
    id: scroller
    default property alias content: inner.data
    property real offset: 0
    property real foot: Style.stepRegionWide
    property color ground: Theme.background  // what it stands on, and fades into
    readonly property real room: Math.max(0, inner.childrenRect.y + inner.childrenRect.height + foot - height)
    signal moved()                           // by hand
    clip: true
    // Drawing on the CPU (a VM), clip does not hold an icon (a Shape) back: drawn through a layer, it does.
    // Scaled software layers can be offset by a whole viewport. At high
    // density use ordinary clipping so the fields stay under the pointer.
    layer.enabled: GraphicsInfo.api === GraphicsInfo.Software && Screen.devicePixelRatio === 1
    onRoomChanged: offset = Math.min(offset, room)
    function bring(item) { follow.bring(item); }   // the page moves just far enough to show it
    function toTop() { offset = 0; }

    // The software layer can start with opaque black pixels until the first
    // scroll. Paint its base explicitly, behind both the content and fades.
    Rectangle {
        anchors.fill: parent
        visible: scroller.layer.enabled
        color: scroller.ground
    }
    Follow { id: follow; inside: inner; at: scroller.offset; room: scroller.room; onMoved: to => scroller.offset = to }
    Fades { view: scroller; ground: scroller.ground; above: scroller.offset; below: scroller.room - scroller.offset }
    Travel { at: scroller.offset; room: scroller.room; onMoved: to => { scroller.offset = to; scroller.moved(); } }
    Item {
        id: inner
        width: scroller.width
        height: scroller.height
        y: -scroller.offset
    }
}
