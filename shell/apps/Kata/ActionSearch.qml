// A local, searchable set of actions for a project. Only the caller can
// handle a key. Labels, search terms and details are always plain text.
import QtQuick
import "../Look"
import "../Parts"

Item {
    id: search
    property var actions: [] // [{key: string, label: string, detail?: string, enabled?: bool}]
    property string hint: Words.tr("Search")
    property string shortcut: "Ctrl+K"
    readonly property bool opened: sheet.open
    signal chosen(string key)

    property Item previous: null
    property string selected: ""
    readonly property string query: field.text.trim().toLowerCase()
    readonly property var matches: actions.filter(a => a.enabled !== false &&
        (a.label + " " + (a.detail ?? "")).toLowerCase().includes(query))
    readonly property int index: matches.findIndex(a => a.key === selected)
    onMatchesChanged: {
        if (!matches.some(a => a.key === selected)) selected = matches[0]?.key ?? "";
        Qt.callLater(reveal);
    }
    function reveal() {
        if (opened && index >= 0) follow.row(index);
    }
    function show(key) {
        if (!visible || !enabled) return;
        if (!opened) previous = Window.window?.activeFocusItem ?? null;
        field.clear();
        selected = matches.some(a => a.key === key) ? key : (matches[0]?.key ?? "");
        sheet.open = true;
        field.take();
        Qt.callLater(reveal);
    }
    function close() {
        sheet.open = false;
        if (previous?.visible && previous.enabled) previous.forceActiveFocus();
        previous = null;
    }
    function move(by) {
        if (!matches.length) return;
        selected = matches[(index + by + matches.length) % matches.length].key;
        reveal();
    }
    function pick(key) {
        if (!opened || !matches.some(a => a.key === key)) return;
        close();
        chosen(key);
    }
    onVisibleChanged: if (!visible && opened) close()
    onEnabledChanged: if (!enabled && opened) close()
    Shortcut {
        sequence: search.shortcut
        enabled: search.enabled && search.visible && search.shortcut !== ""
        onActivated: search.opened ? search.close() : search.show()
    }
    Sheet {
        id: sheet
        anchors.fill: parent
        onDismissed: search.close()
        Column {
            width: parent.width
            spacing: Style.stepItem
            TypeBox {
                id: field
                objectName: "action-filter"
                width: parent.width
                hint: search.hint
                Keys.onDownPressed: search.move(1)
                Keys.onUpPressed: search.move(-1)
                Keys.onTabPressed: search.move(1)
                Keys.onBacktabPressed: search.move(-1)
                Keys.onEscapePressed: search.close()
                onAccepted: search.pick(search.selected)
                input.Accessible.description: search.matches[search.index]?.label ?? empty.text
            }
            Label {
                id: empty
                width: parent.width
                visible: !search.matches.length
                text: Words.tr("No matches for “{query}”", { query: field.text })
                dim: Style.textDim
            }
            ListView {
                id: results
                width: parent.width
                readonly property int rowHeight: Style.rowHeightCompact
                height: Math.min(Math.max(0, sheet.height - field.height - Style.stepRegion * 6), rowHeight * Math.min(count, 8))
                visible: count > 0
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                model: search.matches
                currentIndex: search.index
                highlightMoveDuration: 0
                Follow { id: follow; view: results }
                Fades { view: results; ground: Theme.surface }
                delegate: Pressable {
                    id: row
                    keyboard: false // Keys stay on the filter while navigating results.
                    required property var modelData
                    width: results.width
                    height: results.rowHeight
                    selected: modelData.key === search.selected
                    accessibleName: modelData.label
                    Accessible.description: modelData.detail ?? ""
                    Accessible.selected: selected
                    onClicked: search.pick(modelData.key)
                    Label {
                        anchors { left: parent.left; leftMargin: Style.stepGroup; right: detail.left; rightMargin: Style.stepItem; verticalCenter: parent.verticalCenter }
                        text: row.modelData.label
                        elide: Text.ElideMiddle
                        color: row.selected ? Theme.accentText : Theme.foreground
                    }
                    Label {
                        id: detail
                        anchors { right: parent.right; rightMargin: Style.stepGroup; verticalCenter: parent.verticalCenter }
                        width: Math.min(implicitWidth, parent.width * 0.35)
                        font.pixelSize: Style.caption
                        dim: Style.textDim
                        text: row.modelData.detail ?? ""
                    }
                }
            }
        }
    }
}
