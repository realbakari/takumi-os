// What a right click, the Menu key or a finger held on the sheet opens, at that point. acts: [{ words, keys, act, on }],
// null a gap between two groups. The arrows walk it, Enter does one, Escape or a press outside closes it; opened from
// the keys it is there at once.
import QtQuick
import "../Look"
import "../Parts"

FocusScope {
    id: menu
    property var acts: []
    property bool open: false
    property bool keyed: false
    property int at: -1
    property point from: Qt.point(0, 0)
    signal closed()
    anchors.fill: parent
    z: 20
    visible: open || card.visible

    function show(x, y, list, fromKeys) { acts = list; from = Qt.point(x, y); keyed = !!fromKeys; at = -1; if (fromKeys) walk(1); open = true; forceActiveFocus(); }
    function shut() { if (!open) return; open = false; closed(); }
    function walk(by) {
        const can = [];
        acts.forEach((a, i) => { if (a && a.on !== false) can.push(i); });
        if (!can.length) return;
        const n = can.indexOf(at);
        at = can[n < 0 ? (by > 0 ? 0 : can.length - 1) : (n + by + can.length) % can.length];
    }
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
        readonly property bool above: menu.from.y + height + Style.stepItem > menu.height && menu.from.y > height
        width: Math.min(menu.width - Style.stepItem * 2, Math.max(Style.space(220), Math.ceil(widest.width) + Style.menuPad * 2))
        height: Math.min(menu.height - Style.stepItem * 2, rows.implicitHeight + Style.menuPad * 2)
        x: Math.round(Math.max(Style.stepItem, Math.min(menu.from.x, menu.width - width - Style.stepItem)))
        y: Math.round(Math.max(Style.stepItem, above ? menu.from.y - height : Math.min(menu.from.y, menu.height - height - Style.stepItem)))
        transformOrigin: above ? Item.BottomLeft : Item.TopLeft
        // As wide as its longest line, so no act is cut in a longer language.
        Column {
            id: widest
            visible: false
            Repeater {
                model: menu.acts.filter(a => a)
                Row {
                    id: whole
                    required property var modelData
                    leftPadding: Style.stepGroup; rightPadding: Style.stepGroup
                    spacing: Style.stepRegionWide
                    Label { text: whole.modelData.words; elide: Text.ElideNone }
                    Label { text: whole.modelData.keys ?? ""; elide: Text.ElideNone; font.family: Style.monoFamily; font.pixelSize: Style.micro }
                }
            }
        }
        Flickable {
            id: view
            anchors { fill: parent; margins: Style.menuPad }
            contentHeight: rows.implicitHeight
            boundsBehavior: Flickable.StopAtBounds
            clip: contentHeight > height
            Fades { view: view; ground: Theme.surface }
            Follow { view: view }
            Column {
                id: rows
                width: view.width
                Repeater {
                    model: menu.acts
                    Item {
                        id: slot
                        required property var modelData
                        required property int index
                        width: rows.width
                        height: modelData ? Math.min(Style.rowHeightCompact, Style.space(34)) : Style.stepSnug * 2 + Style.hairline
                        Rectangle { visible: !slot.modelData; anchors.verticalCenter: parent.verticalCenter; x: Style.stepGroup; width: parent.width - x * 2; height: Style.hairline; color: Theme.tint(Style.lineHair) }
                        Pressable {   // keys: the arrows, then Enter
                            anchors.fill: parent
                            visible: !!slot.modelData
                            radius: Style.slotRadius
                            enabled: !!slot.modelData && slot.modelData.on !== false
                            selected: menu.at === slot.index
                            accessibleName: slot.modelData ? slot.modelData.words : ""
                            onClicked: menu.choose(slot.index)
                            Label {
                                anchors { left: parent.left; leftMargin: Style.stepGroup; right: keys.left; rightMargin: Style.stepItem; verticalCenter: parent.verticalCenter }
                                text: slot.modelData ? slot.modelData.words : ""
                                dim: parent.enabled ? 1 : Style.textFaint
                            }
                            Label {
                                id: keys
                                anchors { right: parent.right; rightMargin: Style.stepGroup; verticalCenter: parent.verticalCenter }
                                text: slot.modelData ? slot.modelData.keys ?? "" : ""
                                font.family: Style.monoFamily; font.pixelSize: Style.micro
                                dim: Style.textFaint
                            }
                        }
                    }
                }
            }
        }
    }
}
