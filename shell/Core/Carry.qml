// Drags files out of the Core, all that are carried or one of them. Any app or folder that takes files takes them as
// a copy, and they are let go here (Sources/Carried.qml, ended); dropped back on the Core they stay. A finger presses
// instead (the list has a row for each).
import QtQuick
import "../Look"

Item {
    id: carry
    required property var owner            // Core/Rest.qml
    required property var paths
    required property Item from            // the Pressable it is dragged by, and what the pointer carries a picture of
    readonly property alias hand: hand     // that Pressable's haul
    Connections {
        target: carry.from
        function onHaulingChanged() {
            if (!carry.from.hauling || hand.going.length || !carry.paths.length) return;
            hand.going = carry.paths.slice();
            hand.Drag.mimeData = { "text/uri-list": hand.going.map(p => carry.owner.core.carried.url(p)).join("\r\n") + "\r\n" };
            // The picture first: a drag takes it as it starts, or not at all.
            if (!carry.from.grabToImage(r => { hand.Drag.imageSource = r.url; hand.go(); })) hand.go();
        }
    }
    Item {
        id: hand
        property var going: []
        function go() {
            // Let go before it began: nothing was dragged.
            if (!carry.from.hauling) { going = []; return; }
            carry.owner.carryingOut = true;
            Drag.active = true;
        }
        Drag.dragType: Drag.Automatic
        Drag.supportedActions: Qt.CopyAction
        Drag.proposedAction: Qt.CopyAction
        Drag.onDragFinished: action => {
            const paths = going, back = carry.owner.carryBack;
            going = [];
            carry.owner.carryingOut = false;
            carry.owner.carryBack = false;
            hand.Drag.active = false;
            hand.x = 0; hand.y = 0;
            if (!back) carry.owner.core.carried.ended(paths, action !== Qt.IgnoreAction);
        }
    }
}
