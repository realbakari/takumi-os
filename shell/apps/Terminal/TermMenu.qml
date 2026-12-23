// What a right click, the Menu key or a finger held on the text opens: copy and paste, and what can be done with the
// link or the command under it. Grown from the point; the arrows walk it, Enter does one, Escape or a press outside
// closes it.
import QtQuick
import Takumi.Terminal
import "../Look"
import "../Parts"

Item {
    id: menu
    property TerminalView view
    property TerminalSession session
    property string link: ""
    property int block: -1             // the command under the point, when it printed something
    property point from: Qt.point(0, 0)
    signal findAsked()
    signal copyOutputAsked(int index)
    signal linkAsked(string url)
    signal gone()
    z: 5
    visible: card.open || card.opacity > 0

    function rowsNow() { const all = []; for (const r of rows.children) if (r.visible && r.enabled && r.words !== undefined) all.push(r); return all; }
    function show(x, y) {
        link = view.linkAt(x, y);
        block = -1;
        for (const m of view.marks) if (y >= m.y && y < m.y + m.height && m.hasOutput) block = m.index;
        from = Qt.point(view.x + x, view.y + y);
        card.open = true;
        card.forceActiveFocus();       // the arrows start from here; nothing is chosen until one is pressed
    }
    function done() { card.open = false; gone(); }
    function walk(by) {
        const all = rowsNow(), at = all.findIndex(r => r.activeFocus);
        if (all.length) all[at < 0 ? (by > 0 ? 0 : all.length - 1) : (at + by + all.length) % all.length].forceActiveFocus();
    }

    MouseArea { anchors.fill: parent; enabled: card.open; acceptedButtons: Qt.AllButtons; onPressed: menu.done() }
    Popover {
        id: card
        readonly property bool above: menu.from.y + height + Style.stepItem > menu.height && menu.from.y > height
        width: Math.min(menu.width - Style.stepItem * 2, rows.widest + Style.menuPad * 2)
        height: rows.implicitHeight + Style.menuPad * 2
        x: Math.round(Math.max(Style.stepItem, Math.min(menu.from.x, menu.width - width - Style.stepItem)))
        y: Math.round(Math.max(Style.stepItem, above ? menu.from.y - height : Math.min(menu.from.y, menu.height - height - Style.stepItem)))
        transformOrigin: above ? Item.BottomLeft : Item.TopLeft
        Keys.onPressed: event => {
            if (event.key === Qt.Key_Escape) menu.done();
            else if (event.key === Qt.Key_Down || event.key === Qt.Key_Tab) menu.walk(1);
            else if (event.key === Qt.Key_Up || event.key === Qt.Key_Backtab) menu.walk(-1);
            event.accepted = true;
        }
        Column {
            id: rows
            readonly property real widest: { let w = Style.space(220); for (const r of children) if (r.visible) w = Math.max(w, r.implicitWidth); return Math.ceil(w); }
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: Style.menuPad }
            MenuRow { visible: menu.link !== ""; words: Words.tr("Open link"); onClicked: { menu.linkAsked(menu.link); menu.done(); } }
            MenuRow { visible: menu.link !== ""; words: Words.tr("Copy link"); onClicked: { menu.view.copyText(menu.link); menu.done(); } }
            MenuRow { words: Words.tr("Copy"); keys: "Ctrl+Shift+C"; enabled: !!menu.view && menu.view.hasSelection; opacity: enabled ? 1 : Style.textFaint; onClicked: { menu.view.copy(); menu.view.clearSelection(); menu.done(); } }
            MenuRow { words: Words.tr("Paste"); keys: "Ctrl+Shift+V"; enabled: !!menu.session && menu.session.alive; opacity: enabled ? 1 : Style.textFaint; onClicked: { menu.done(); menu.view.pasteClipboard(); } }
            MenuRow { words: Words.tr("Select all"); keys: "Ctrl+Shift+A"; onClicked: { menu.view.selectAll(); menu.done(); } }
            MenuRow { visible: menu.block >= 0; words: Words.tr("Copy output"); onClicked: { menu.copyOutputAsked(menu.block); menu.done(); } }
            MenuRow { words: Words.tr("Find"); keys: "Ctrl+Shift+F"; onClicked: { menu.done(); menu.findAsked(); } }
        }
    }
}
