// The menu under a button in the window's bar: what is done now and then, so the bar itself keeps to what is done
// often. acts: [{ words, meaning, act, on }], an act that cannot be done now (on: false) faint. It grows from its
// button (anchor), its right edge under the button's. The arrows walk it, Enter does one, Escape or a press outside
// closes it; opened from the keys it is there at once.
import QtQuick
import "../Look"
import "../Parts"

FocusScope {
    id: menu
    property var acts: []
    property Item anchor: null
    property bool open: false
    property bool keyed: false
    property int at: -1
    signal closed()
    anchors.fill: parent
    z: 20
    visible: open || card.visible

    function show(fromKeys) { keyed = !!fromKeys; at = fromKeys ? 0 : -1; open = true; forceActiveFocus(); }
    function shut() { if (!open) return; open = false; closed(); }
    function walk(by) { if (acts.length) at = at < 0 ? (by > 0 ? 0 : acts.length - 1) : (at + by + acts.length) % acts.length; }
    function choose(i) {
        const a = acts[i];
        if (!a || a.on === false) return;
        shut();
        a.act();
    }
    Keys.onPressed: event => {
        if (!open) return;
        if (event.key === Qt.Key_Escape) shut();
        else if (event.key === Qt.Key_Down || event.key === Qt.Key_Tab) walk(1);
        else if (event.key === Qt.Key_Up || event.key === Qt.Key_Backtab) walk(-1);
        else if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) && !event.isAutoRepeat) choose(at);
        event.accepted = true;
    }

    MouseArea { anchors.fill: parent; enabled: menu.open; acceptedButtons: Qt.AllButtons; onPressed: menu.shut() }
    Popover {
        id: card
        open: menu.open
        instant: menu.keyed
        readonly property real under: menu.anchor && menu.open ? menu.anchor.mapToItem(menu, menu.anchor.width, 0).x : edge
        property real edge: menu.width - Style.stepItem
        onUnderChanged: if (menu.open) edge = under
        x: Math.round(Math.max(Style.stepItem, Math.min(edge, menu.width - Style.stepItem) - width))
        y: Style.stepTight
        width: Math.min(menu.width - Style.stepItem * 2, Math.max(Style.space(200), Math.ceil(widest.width) + Style.menuPad * 2 + Style.stepGroup * 2))
        height: rows.implicitHeight + Style.menuPad * 2
        transformOrigin: Item.TopRight
        // As wide as its longest line, so no act is cut in a longer language.
        Column {
            id: widest
            visible: false
            Repeater { model: menu.acts; Label { required property var modelData; text: modelData.words; elide: Text.ElideNone } }
        }
        Column {
            id: rows
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: Style.menuPad }
            Repeater {
                model: menu.acts
                Pressable {   // keys: the arrows, then Enter
                    id: row
                    required property var modelData
                    required property int index
                    width: rows.width
                    height: Style.rowHeightCompact
                    radius: Style.slotRadius
                    enabled: modelData.on !== false
                    selected: menu.at === index
                    accessibleName: modelData.words
                    onClicked: menu.choose(index)
                    Label {
                        anchors { left: parent.left; leftMargin: Style.stepGroup; right: parent.right; rightMargin: Style.stepGroup; verticalCenter: parent.verticalCenter }
                        text: row.modelData.words
                        dim: row.enabled ? 1 : Style.textFaint
                    }
                }
            }
        }
    }
}
