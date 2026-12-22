// What takes the keyboard inside a page comes into sight with it: a button reached with Tab, a field, a row. A Flickable
// or a list has one, Follow { view: page }; Scroller.qml has its own. The page never moves under a press: what was
// pressed at the edge is brought in when the hand lets go, and a page the hand moved meanwhile stays where it was put.
// Coming back to a window is not taking the keyboard: its page stays too.
import QtQuick
import QtQuick.Window
import "../Look"

Item {
    id: follow
    property Flickable view: null                           // the page it moves. One that moves another way says instead
    property Item inside: view ? view.contentItem : null    // what holds its content,
    property real at: view ? view.contentX + view.contentY : 0   // how far it has gone
    property real room: 0                                   // and how far it can,
    signal moved(real to)                                   // and moves itself
    readonly property Item taken: Window.activeFocusItem
    property Item last: null
    property bool owed: false
    property real stood: 0
    // It lies over the page, where it hears a press that something in the page takes; it takes none itself.
    anchors.fill: parent
    z: 1
    Component.onCompleted: if (view) parent = view
    onTakenChanged: if (taken && taken !== last) { last = taken; Qt.callLater(look); }
    function look() {
        owed = hand.active;
        if (owed) { stood = at; return; }
        if (!visible || !inside) return;
        for (let p = taken; p; p = p.parent) if (p === inside) { bring(taken); return; }
    }
    // The page moves just far enough to show it clear of its soft ends (Fades.qml): a field with the name above it.
    function bring(item) {
        if (!item || !inside) return;
        for (let p = item.parent; p && p !== inside; p = p.parent) if (typeof p.take === "function") { item = p; break; }
        const spot = item.mapToItem(inside, 0, 0);
        if (!view) { moved(along(spot.y, item.height, at, height, room)); return; }
        const left = view.originX - view.leftMargin, top = view.originY - view.topMargin;
        const x = left + along(spot.x - left, item.width, view.contentX - left, view.width, view.contentWidth + view.leftMargin + view.rightMargin - view.width);
        const y = top + along(spot.y - top, item.height, view.contentY - top, view.height, view.contentHeight + view.topMargin + view.bottomMargin - view.height);
        if (x === view.contentX && y === view.contentY) return;
        view.cancelFlick();
        view.contentX = x;
        view.contentY = y;
    }
    // The row the arrows chose, by its number; the list makes it first, when it is far off. positionViewAtIndex alone
    // stops at the very edge, under the soft end. A row pressed is in sight already, and stays under the hand.
    function row(index) {
        if (hand.active || index < 0 || index >= view.count) return;
        view.positionViewAtIndex(index, ListView.Contain);
        bring(view.itemAtIndex(index));
    }
    // Something larger than what is seen stays as it is while any of it shows.
    function along(start, size, gone, seen, most) {
        const end = start + size, spare = Math.min(Style.fadeEdge, Math.max(0, (seen - size) / 2));
        if (size > seen && start < gone + seen && end > gone) return gone;
        const to = start - spare < gone ? start - spare : end + spare > gone + seen ? end + spare - seen : gone;
        return Math.max(0, Math.min(Math.max(0, most), to));
    }
    PointHandler {
        id: hand
        acceptedButtons: Qt.AllButtons
        onActiveChanged: if (!active && follow.owed) { follow.owed = false; if (Math.abs(follow.at - follow.stood) < 1) follow.look(); }
    }
}
