// A schematic of the live strips on one screen. No screenshots, no saved sessions.
import QtQuick
import QtQuick.Window
import Quickshell
import Quickshell.Io
import "../Look"
import "../Look/Atlas.js" as Atlas
import "../Parts"

FocusScope {
    id: map
    required property var owner
    required property bool active
    readonly property var niri: owner.niri
    readonly property var core: owner.core
    property var moving: null
    property int selectedId: -1
    property int selectedWindow: -1
    // Typing finds a window, on any screen (Look/Atlas.js, found). While the screen is shared titles are neither shown nor
    // searched.
    property string query: ""
    readonly property bool finding: query.trim() !== "" && !moving
    readonly property var hits: active && finding ? Atlas.found(Atlas.rows(niri.workspaces, niri.windows, owner.minimisedIds, null), query,
        t => [owner.nameFor(app(t)), niri.sharing ? "" : t.title]) : null
    readonly property var rows: hits ? hits.rows : active ? Atlas.rows(niri.workspacesOn(owner.output), niri.windows, owner.minimisedIds, moving) : []
    // The words change, and then what is selected: hits has followed query by the line after it is set.
    function seek(words) {
        query = words;
        rail.keyboard = false;
        if (!hits) { if (!moving) reset(); }
        else if (hits.best) select(rows.find(r => r.id === hits.best.space), hits.best.window);
        else { selectedId = -1; selectedWindow = -1; }
    }
    readonly property int at: rows.findIndex(r => r.id === selectedId)
    readonly property var selection: rows[at] ?? null
    readonly property var tile: selection?.tiles.find(t => t.id === selectedWindow) ?? null
    readonly property int rowSize: Style.space(84)
    implicitWidth: Style.coreOpenWidth
    implicitHeight: Math.min(Style.coreOpenMax, Screen.height - Style.gap * 3,
        head.height + foot.height + Math.max(1, rows.length) * rowSize + Style.stepRegion * 2)
    enabled: active

    function titleOf(r) {
        return r.name || (r.fresh ? Words.tr("New workspace") : Words.tr("Workspace {n}", {n: r.idx}));
    }
    function app(t) { return owner.appOf(t.app, t.title); }
    function select(r, id) {
        if (!r) return;
        rail.keyboard = false;
        selectedId = r.id;
        selectedWindow = id ?? r.tiles.find(t => t.current)?.id ?? r.tiles[0]?.id ?? -1;
        if (at >= 0) list.positionViewAtIndex(at, ListView.Contain);
    }
    function reset() {
        moving = null;
        const current = rows.find(r => r.current) ?? rows[0];
        if (current) select(current);
        else { selectedId = -1; selectedWindow = -1; }
    }
    function beginMove(id) {
        const w = niri.windows.find(v => v.id === id && v.workspace_id === owner.workspace?.id);
        if (!w || send.running) return;
        const appId = owner.appOf(w.app_id, w.title);
        selectedId = -1;
        moving = { id: id, home: w.workspace_id, appId: appId, name: owner.nameFor(appId) };
        Qt.callLater(() => { if (active && moving) select(rows[0]); });
    }
    function cancel() {
        if (moving) reset();
        else if (query !== "") seek("");
        else core.close();
    }
    // The selected window is asked to close, as its own button asks it; the map stays for the next one.
    function closeTile() { if (tile && !moving) Quickshell.execDetached(["takumi", "window", "act", "close", String(tile.id)]); }
    function commit() {
        if (active && finding && !rows.length) { const words = query; core.search(words); return; }
        if (!active || sourceLost || !selection || send.running) return;
        if (moving) {
            send.destination = titleOf(selection);
            send.command = ["takumi", "window", "act", "send", String(moving.id), String(moving.home), String(selection.id)];
            send.running = true;
        } else if (tile) niri.focusWindow(tile.id);
        else if (!selection.tiles.length) niri.focusWorkspace(selection.idx);
        else return;
        core.close();
    }
    function overview() { core.close(); niri.action(["toggle-overview"]); }
    onActiveChanged: {
        query = "";
        if (!active) { moving = null; rail.counts = []; return; }
        rail.keyboard = false;
        rail.cursorMinute = -1;
        if (!moving) reset();
        Qt.callLater(() => { if (active) map.forceActiveFocus(); });
    }
    PanelRefresh {
        active: map.active && !map.niri.sharing
        onRequested: if (!samples.running) samples.running = true
    }
    readonly property bool sourceLost: active && !!moving && (!niri.connected
        || owner.workspace?.id !== moving.home
        || !niri.windows.some(w => w.id === moving.id && w.workspace_id === moving.home))
    // Closing clears moving and active. Let the source binding settle first.
    onSourceLostChanged: if (sourceLost) Qt.callLater(() => { if (map.sourceLost) map.core.close(); })
    onRowsChanged: {
        if (!active) return;
        // Do not silently select a different target when a workspace disappears.
        if (at >= 0) Qt.callLater(() => { if (at >= 0) list.positionViewAtIndex(at, ListView.Contain); });
    }
    Process {
        id: send
        property string destination
        onExited: code => map.core.notice(code === 0 ? "apps" : "warn",
            code === 0 ? Words.tr("Moved to {name}", {name: destination}) : Words.tr("Could not move this window"), "", -1)
    }
    Connections {
        target: map.niri
        function onSharingChanged() { if (map.niri.sharing) rail.counts = []; }
    }
    Process {
        id: samples
        command: ["takumi", "earlier", "rhythm"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (!map.active || map.niri.sharing) return;
                try { rail.counts = JSON.parse(text); } catch (_) { rail.counts = []; }
            }
        }
    }
    Keys.onPressed: e => {
        const k = e.key, step = k === Qt.Key_Left || k === Qt.Key_Up ? -1 : 1;
        if (k === Qt.Key_Escape) { if (!e.isAutoRepeat) cancel(); }
        else if (k === Qt.Key_Tab && !moving) rail.keyboard = !rail.keyboard;
        else if (e.modifiers & Qt.ControlModifier) {
            if (k === Qt.Key_O && !moving) overview();
            else if (k === Qt.Key_M && !moving && tile && selection.current && !finding) beginMove(tile.id);
            else return;
        }
        else if (k === Qt.Key_Delete) { if (!e.isAutoRepeat) closeTile(); }
        else if (k === Qt.Key_Backspace) seek(Array.from(query).slice(0, -1).join(""));
        else if (k === Qt.Key_Up || k === Qt.Key_Down) select(rows[Math.max(0, Math.min(rows.length - 1, at + step))]);
        else if (k === Qt.Key_Left || k === Qt.Key_Right) {
            if (rail.keyboard) rail.walk(step * ((e.modifiers & Qt.ShiftModifier) ? 1 : 15));
            else if (!moving && selection) {
                const t = selection.tiles, i = t.findIndex(v => v.id === selectedWindow);
                if (t[i + step]) select(selection, t[i + step].id);
            }
        } else if ((k === Qt.Key_Return || k === Qt.Key_Enter) && !e.isAutoRepeat) {
            if (rail.keyboard) rail.choose(); else commit();
        } else if (!moving && e.text !== "" && e.text >= " " && !(e.modifiers & (Qt.AltModifier | Qt.MetaModifier)) && (e.text !== " " || query !== "")) {
            seek(query + e.text);
        } else return;
        e.accepted = true;
    }

    component Action: Pressable {
        required property string word
        property bool primary: false
        accessibleName: word
        height: Style.menuRow
        width: Math.min(label.implicitWidth + Style.stepRegionWide, map.width * 0.34)
        radius: height / 2
        raised: true
        color: primary ? Theme.accent : Theme.tint(hovered ? Style.fillPressed : Style.fillField)
        opacity: enabled ? 1 : Style.textFaint
        Label {
            id: label
            anchors.centerIn: parent; width: parent.width - Style.stepBlock
            horizontalAlignment: Text.AlignHCenter
            text: parent.word
            color: parent.primary ? Theme.accentInk : Theme.foreground
            font.weight: Font.DemiBold
        }
    }
    Item {
        id: head
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: Style.stepRegion }
        height: Style.menuRow + Style.stepRegion
        Label {
            id: heading
            anchors { left: parent.left; verticalCenter: topAction.verticalCenter }
            width: Math.min(Math.ceil(implicitWidth), topAction.x - Style.stepItem)
            elide: map.query !== "" ? Text.ElideLeft : Text.ElideRight
            text: map.moving ? Words.tr("Move {app}", {app: map.moving.name}) : map.query !== "" ? map.query : Words.tr("Workspaces")
            font.pixelSize: Style.display; font.weight: Font.DemiBold
        }
        // The typed words are the heading, with the caret after them; beside it, what typing does, then what it found.
        Rectangle {
            id: mark
            visible: map.query !== ""
            anchors { left: heading.right; leftMargin: Style.stepHair; verticalCenter: heading.verticalCenter }
            width: Style.stepHair; height: Style.display; color: Theme.accent
        }
        Label {
            visible: !map.moving && x + implicitWidth < topAction.x
            anchors { left: mark.visible ? mark.right : heading.right; leftMargin: Style.stepItem; baseline: heading.baseline }
            text: !map.finding ? Words.tr("Type to find a window") : map.hits?.count ? Words.n(map.hits.count, "{n} window", "{n} windows") : ""
            dim: Style.textDim; font.pixelSize: Style.caption
        }
        Action {
            id: topAction
            anchors.right: parent.right
            word: map.moving ? Words.tr("Cancel") : Words.tr("Overview") + "  ↗"
            onClicked: map.moving ? map.cancel() : map.overview()
        }
    }

    ListView {
        id: list
        anchors { left: parent.left; right: parent.right; top: head.bottom; bottom: foot.top; leftMargin: Style.stepGroup; rightMargin: Style.stepGroup }
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: map.rows.length
        delegate: Pressable {
            id: lane
            required property int index
            readonly property var space: map.rows[index]
            readonly property bool picked: !!space && space.id === map.selectedId
            width: list.width
            height: map.rowSize - Style.stepSnug
            radius: Style.tileRadius
            selected: picked && !rail.keyboard
            animateFill: false
            accessibleName: !space ? "" : !map.moving ? map.titleOf(space)
                : space.fresh ? Words.tr("Move to a new workspace") : Words.tr("Move to workspace {name}", {name: space.name || String(space.idx)})
            onClicked: if (space) { map.select(space); if (!map.moving) map.commit(); }
            border.width: Style.hairline
            border.color: selected ? Theme.accentTint(Style.rimTop) : "transparent"
            Rectangle {
                visible: !!lane.space?.current
                anchors.verticalCenter: parent.verticalCenter
                width: Style.stepTight; height: Style.menuRow; radius: width / 2; color: Theme.accent
            }
            Rectangle {
                id: miniature
                visible: lane.width >= Style.space(500)
                x: Style.stepBlock
                anchors.verticalCenter: parent.verticalCenter
                width: visible ? Style.space(66) : 0
                height: Style.menuRow
                radius: Style.stepSnug
                color: Theme.withAlpha(Theme.background, Style.shadow)
                border.width: Style.hairline
                border.color: Theme.tint(Style.rimTop)
                Item {
                    anchors.fill: parent; anchors.margins: Style.stepTight
                    Repeater {
                        model: lane.space?.layout ?? []
                        Rectangle {
                            required property var modelData
                            x: modelData.x * parent.width
                            y: modelData.y * parent.height
                            width: Math.max(0, modelData.w * parent.width - Style.hairline)
                            height: Math.max(0, modelData.h * parent.height - Style.hairline)
                            radius: Style.stepHair
                            color: lane.picked && modelData.id === map.selectedWindow && !map.moving
                                ? Theme.accent : Theme.tint(Style.scrim)
                            Behavior on color { ColorAnimation { duration: Style.calmFade } }
                        }
                    }
                }
                Icon {
                    visible: !lane.space?.layout.length
                    anchors.centerIn: parent
                    name: lane.space?.tiles.length ? "unfill" : "strip"
                    size: Style.iconSmall
                }
            }
            Column {
                id: caption
                x: miniature.x + miniature.width + (miniature.visible ? Style.stepGroup : 0)
                width: Math.min(Style.space(128), lane.width * 0.33)
                anchors.verticalCenter: parent.verticalCenter
                spacing: Style.stepTight
                Label { width: parent.width; text: lane.space ? map.titleOf(lane.space) : ""; font.pixelSize: Style.subtitle; font.weight: Font.DemiBold }
                Label {
                    width: parent.width; font.pixelSize: Style.caption; dim: Style.textDim
                    text: lane.space?.tiles.length ? Words.n(lane.space.tiles.length, "{n} window", "{n} windows") : Words.tr("Empty")
                }
            }
            ListView {
                id: cards
                anchors { left: caption.right; leftMargin: Style.stepItem; right: parent.right; rightMargin: Style.stepGroup; verticalCenter: parent.verticalCenter }
                height: Style.field; clip: true
                orientation: ListView.Horizontal
                boundsBehavior: Flickable.StopAtBounds
                spacing: Style.stepSnug
                model: lane.space?.tiles.length ?? 0
                currentIndex: lane.picked ? (lane.space?.tiles.findIndex(t => t.id === map.selectedWindow) ?? -1) : -1
                highlightMoveDuration: Style.glide
                delegate: Pressable {
                    id: card
                    required property int index
                    readonly property var entry: lane.space?.tiles[index]
                    readonly property string appId: entry ? map.app(entry) : ""
                    readonly property string label: map.owner.nameFor(appId)
                    // The room there is, shared: a title is what tells two windows of one app apart.
                    width: Math.min(cards.width, Math.max(Style.space(144), Math.min(Style.space(240), Math.floor((cards.width - cards.spacing * (cards.count - 1)) / Math.max(1, cards.count)))))
                    height: cards.height
                    selected: lane.picked && !map.moving && !rail.keyboard && entry?.id === map.selectedWindow
                    color: selected ? Theme.accentTint(Style.rimTop) : Theme.tint(hovered ? Style.fillPressed : Style.fillField)
                    raised: true
                    accessibleName: !map.niri.sharing && entry?.title ? entry.title : label
                    onClicked: if (entry) { map.select(lane.space, entry.id); if (!map.moving) map.commit(); }
                    AppIcon {
                        id: face
                        anchors { left: parent.left; leftMargin: Style.stepItem; verticalCenter: parent.verticalCenter }
                        size: Style.menuRow
                        source: map.owner.iconFor(card.appId)
                        name: card.label
                    }
                    Column {
                        spacing: Style.stepHair
                        anchors { left: face.right; leftMargin: Style.stepSnug; right: parent.right; rightMargin: Style.stepItem; verticalCenter: parent.verticalCenter }
                        Label { width: parent.width; text: card.label; font.pixelSize: Style.body; font.weight: Font.DemiBold }
                        Label {
                            width: parent.width
                            text: card.entry?.title ?? ""
                            visible: !!text && text !== card.label && !map.niri.sharing
                            dim: Style.textDim
                            font.pixelSize: Style.caption
                        }
                    }
                    Icon {
                        visible: !!card.entry?.floating || !!card.entry?.stacked
                        name: card.entry?.floating ? "unfill" : "strip"
                        anchors { right: parent.right; top: parent.top; margins: Style.stepHair }
                        size: Style.micro
                    }
                }
                onCountChanged: if (map.moving && lane.picked) positionViewAtEnd()
                Connections {
                    target: lane
                    function onPickedChanged() {
                        if (map.moving && lane.picked) Qt.callLater(() => cards.positionViewAtEnd());
                    }
                }
                footer: Item {
                    width: ghost.visible ? ghost.width + Style.stepSnug : 0; height: cards.height
                    Rectangle {
                        id: ghost
                        visible: !!map.moving && lane.picked
                        width: Style.field; height: parent.height; radius: Style.rowRadius
                        color: Theme.accentTint(Style.rimTop)
                        border.color: Theme.accent
                        AppIcon {
                            anchors.centerIn: parent
                            size: Style.iconSlot
                            source: map.moving ? map.owner.iconFor(map.moving.appId) : ""
                            name: map.moving?.name ?? ""
                        }
                    }
                }
            }
        }
        spacing: Style.stepSnug
    }
    Label {
        visible: map.finding && !map.rows.length
        anchors { left: list.left; right: list.right; verticalCenter: list.verticalCenter }
        horizontalAlignment: Text.AlignHCenter
        text: Words.tr("No open window by that name · Enter searches everything")
        dim: Style.textDim
    }
    Item {
        id: foot
        anchors { bottom: parent.bottom; left: parent.left; right: parent.right; margins: Style.stepRegion }
        height: Style.menuRow + Style.stepGroup
        Action {
            id: action
            anchors { right: parent.right; bottom: parent.bottom }
            visible: !!map.moving || !map.finding && !!map.tile && !!map.selection?.current
            primary: !!map.moving
            word: map.moving ? Words.tr("Move here") : Words.tr("Move") + "  Ctrl+M"
            enabled: !!map.selection && !send.running
            onClicked: if (map.moving) map.commit(); else if (map.tile) map.beginMove(map.tile.id)
        }
        Label {
            id: when
            anchors { left: parent.left; verticalCenter: action.verticalCenter }
            width: Style.space(80)
            visible: !map.moving
            text: rail.preview ? rail.reading : Words.tr("Earlier")
            font.weight: Font.DemiBold
            color: rail.preview ? Theme.accent : Theme.foreground
        }
        DayRail {
            id: rail
            anchors { left: when.right; leftMargin: Style.stepBlock; right: action.visible ? action.left : parent.right; rightMargin: Style.stepBlock; verticalCenter: action.verticalCenter }
            visible: !map.moving
            onChosen: stamp => { map.core.close(); Quickshell.execDetached(["takumi", "earlier", "open", "today " + stamp]); }
        }
        Label {
            visible: !!map.moving
            anchors { left: parent.left; right: action.left; rightMargin: Style.stepGroup; verticalCenter: action.verticalCenter }
            text: map.selection ? map.titleOf(map.selection) : Words.tr("Choose a workspace")
            dim: Style.textDim
        }
    }
}
