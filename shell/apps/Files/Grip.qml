// How the pointer holds an item, the same in both lenses: a press chooses it (Ctrl adds or takes away, Shift
// reaches to it), a double press opens it, the right button asks what to do with it, and a drag carries what is
// chosen out of the window as file addresses, to a folder here or to any app that takes files. A folder takes
// what is let go on it. A finger scrolls the folder instead of carrying, and held still it asks as the right
// button does.
import QtQuick
import "../Look"
import "../Parts"

PressArea {
    id: grip
    property var store: null
    property int index: -1
    property var item: null
    signal menu(real x, real y)
    anchors.fill: parent
    hoverEnabled: true
    drag.target: finger ? null : carried
    drag.threshold: Style.stepItem
    onPressed: m => {
        if (store.chosen[item.name] !== true && (m.button === Qt.RightButton || !(m.modifiers & (Qt.ControlModifier | Qt.ShiftModifier)))) store.moveTo(index, false);
        carried.Drag.mimeData = { "text/uri-list": store.targetPaths().map(p => store.url(p)).join("\r\n") };
    }
    onClicked: m => {
        if (m.button === Qt.RightButton) return;
        if (m.modifiers & Qt.ControlModifier) store.toggle(index);
        else if (m.modifiers & Qt.ShiftModifier) store.moveTo(index, true);
        else store.moveTo(index, false);
    }
    onAsked: (x, y) => { const p = mapToItem(null, x, y); grip.menu(p.x, p.y); }
    onDoubleClicked: m => { if (m.button === Qt.LeftButton) store.activate(item); }

    // What a drag carries: an item of nothing, so the row stays where it is while the files travel.
    Item {
        id: carried
        width: parent.width
        height: parent.height
        Drag.active: grip.drag.active
        Drag.dragType: Drag.Automatic
        Drag.supportedActions: Qt.CopyAction
        Drag.proposedAction: Qt.CopyAction
        Drag.onActiveChanged: if (Drag.active) grip.store.draggingOut = true
        Drag.onDragFinished: { grip.store.draggingOut = false; carried.x = 0; carried.y = 0; }
    }

    DropArea {
        id: into
        anchors.fill: parent
        enabled: grip.item !== null && grip.item.kind === "folder"
        keys: ["text/uri-list"]
        onDropped: d => grip.store.letGo(d, grip.store.pathOf(grip.item))
    }
    readonly property bool taking: into.containsDrag
}
