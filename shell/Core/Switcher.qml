// The windows Super+Tab goes through, while it is held (Sources/Switching.qml, docs/the-strip.md "Switching windows"):
// the most recent first, each with its app's icon, its name and what is in it; under them the whole title of the one
// chosen, where it is, and what an agent in it wants. niri lets no program but itself see inside another window, so
// there are no pictures of them here.
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Wayland._ShortcutsInhibitor
import "../Look"
import "../Parts"

Scope {
    id: root
    required property var screen
    required property string output
    required property var sw                 // Sources/Switching.qml
    required property var owner              // Rest.qml: its agents, its names for apps
    readonly property var niri: sw.niri
    readonly property bool mine: sw.active && sw.output === output
    Binding { target: root.sw; property: "minimised"; value: root.owner.minimisedIds; when: root.niri.focusedOutput === root.output; restoreMode: Binding.RestoreNone }

    // The keyboard, from the first press on. Under everything while it is not needed, so that a film or a game keeps
    // the screen to itself, and always there, because a new surface costs a slow laptop a tap's whole length.
    PanelWindow {
        id: grab
        screen: root.screen
        anchors { top: true; left: true }
        implicitWidth: 1; implicitHeight: 1
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        mask: Region {}
        WlrLayershell.namespace: "takumi-switcher-keys"
        WlrLayershell.layer: root.mine ? WlrLayer.Overlay : WlrLayer.Background
        WlrLayershell.keyboardFocus: root.mine ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        // Super stays down, so niri would take the arrows, Q and Escape for its own keys.
        ShortcutInhibitor { window: grab; enabled: true }
        Item {
            anchors.fill: parent
            focus: true
            Window.onActiveChanged: if (Window.active && root.mine) root.sw.grabbed()
            Keys.onPressed: e => {
                e.accepted = true;
                if (!root.mine) return;
                const k = e.key;
                if (k === Qt.Key_Tab || k === Qt.Key_Right || k === Qt.Key_Down) root.step(k === Qt.Key_Tab && e.modifiers & Qt.ShiftModifier ? -1 : 1);
                else if (k === Qt.Key_Backtab || k === Qt.Key_Left || k === Qt.Key_Up) root.step(-1);
                else if (e.nativeScanCode === 49 || k === Qt.Key_QuoteLeft || k === Qt.Key_AsciiTilde) root.step(e.modifiers & Qt.ShiftModifier ? -1 : 1, true);   // the key above Tab, on any keyboard
                else if (k === Qt.Key_Home) root.sw.choose(root.sw.windows[0]?.id);
                else if (k === Qt.Key_End) root.sw.choose(root.sw.windows[root.sw.windows.length - 1]?.id);
                else if (e.isAutoRepeat) return;
                else if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space) root.sw.commit();
                else if (k === Qt.Key_Escape) root.sw.cancel();
                else if (k === Qt.Key_Q) { root.sw.show(); root.sw.closeChosen(); }
            }
            Keys.onReleased: e => {
                e.accepted = true;
                if (root.mine && [Qt.Key_Meta, Qt.Key_Super_L, Qt.Key_Super_R, Qt.Key_Alt].includes(e.key)) root.sw.commit();
            }
        }
    }
    function step(by, app) { sw.step(by, app === true); sw.show(); }

    PanelWindow {
        id: win
        readonly property int margin: Style.space(64)            // the shadow's room
        readonly property int cell: Style.switchCellWidth
        readonly property int most: Math.max(1, Math.floor((root.screen.width - Style.gap * 4 - Style.stepGroup * 2) / cell))
        readonly property int count: root.sw.windows.length
        screen: root.screen
        visible: root.mine && root.sw.shown
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        implicitWidth: card.width + margin * 2
        implicitHeight: card.height + margin * 2
        mask: Region { item: card }
        WlrLayershell.namespace: "takumi-switcher"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        BackgroundEffect.blurRegion: Style.glow && Theme.glassAllowed ? glass : null
        Region { id: glass; item: card; radius: card.radius }

        Rectangle {
            id: card
            anchors.centerIn: parent
            // As wide as its windows, and never too narrow to read a title by.
            width: Math.max(Math.min(Style.coreOpenWidth, root.screen.width - Style.gap * 4), Math.min(win.count, win.most) * win.cell + Style.stepGroup * 2)
            height: row.height + foot.height + Style.stepGroup * 2 + Style.stepItem
            radius: Style.coreOpenRadius
            color: Theme.withAlpha(Theme.surface, Style.glow && Theme.glassAllowed ? Style.glassAlpha(true, Theme.mode === "light") : Style.coreFillOpen)
            border.width: Style.hairline; border.color: Theme.tint(Style.rimTop)
            Elevation { anchors.fill: parent; radius: parent.radius; level: 32; z: -1 }
            Accessible.role: Accessible.List
            Accessible.name: Words.tr("Switch windows")

            ListView {
                id: row
                anchors { top: parent.top; topMargin: Style.stepGroup; horizontalCenter: parent.horizontalCenter }
                width: Math.min(win.count, win.most) * win.cell
                height: Style.switchCellHeight - (root.sw.windows.some(w => root.titleOf(w) !== "") ? 0 : Style.stepBlock)   // no line for titles where none has one
                orientation: ListView.Horizontal
                clip: win.count > win.most
                interactive: win.count > win.most
                boundsBehavior: Flickable.StopAtBounds
                model: root.sw.windows
                currentIndex: root.sw.windows.findIndex(w => w.id === root.sw.chosen)
                highlightMoveDuration: 0                      // a key moves it: nothing to wait for
                highlightFollowsCurrentItem: true
                // The one chosen stays clear of the soft ends, with half of its neighbour in sight.
                highlightRangeMode: win.count > win.most ? ListView.ApplyRange : ListView.NoHighlightRange
                preferredHighlightBegin: win.cell / 2
                preferredHighlightEnd: width - win.cell / 2
                Fades { view: row; ground: Theme.surface }
                delegate: Pressable {
                    id: tile
                    required property var modelData
                    readonly property bool on: modelData.id === root.sw.chosen
                    readonly property string appId: root.owner.appOf(modelData.app_id, modelData.title)
                    readonly property string app: root.nameOf(modelData)
                    readonly property string title: root.titleOf(modelData)
                    readonly property bool wants: modelData.is_urgent || root.agentIn(modelData.id)?.state === "waiting"
                    width: win.cell; height: row.height
                    radius: Style.tileRadius
                    color: pressed ? Theme.tint(Style.fillPressed) : on ? Theme.accentTint(Style.fillSelected) : hovered ? Theme.tint(Style.fillHover) : "transparent"
                    border.width: on ? 1.5 : 0; border.color: Theme.accent
                    accessibleName: [app, title].filter(Boolean).join(", ")
                    onClicked: { root.sw.choose(modelData.id); root.sw.commit(); }
                    AppIcon {
                        id: icon
                        anchors { top: parent.top; topMargin: Style.stepGroup; horizontalCenter: parent.horizontalCenter }
                        size: Style.switchIcon
                        name: tile.app
                        source: root.owner.iconFor(tile.appId)
                        opacity: root.sw.minimised.includes(tile.modelData.id) ? Style.markRest : 1
                    }
                    Rectangle {   // it waits for you
                        visible: tile.wants
                        anchors { right: icon.right; top: icon.top; margins: -Style.stepHair }
                        width: Style.space(12); height: width; radius: width / 2
                        color: Theme.waiting
                        border.width: Style.stepHair; border.color: Theme.surface
                    }
                    Label {
                        id: name
                        anchors { left: parent.left; right: parent.right; margins: Style.stepItem; top: icon.bottom; topMargin: Style.stepItem }
                        horizontalAlignment: Text.AlignHCenter
                        text: tile.app
                        font.pixelSize: Style.caption
                    }
                    Label {
                        anchors { left: name.left; right: name.right; top: name.bottom; topMargin: Style.stepHair }
                        horizontalAlignment: Text.AlignHCenter
                        text: tile.title
                        font.pixelSize: Style.micro; font.weight: Font.Normal
                        dim: Style.textDim
                    }
                }
            }
            Rectangle {
                id: rule
                anchors { left: parent.left; right: parent.right; margins: Style.stepRegion; top: row.bottom; topMargin: Style.stepItem }
                height: Style.hairline; color: Theme.tint(Style.lineHair)
            }
            Item {
                id: foot
                anchors { left: parent.left; right: parent.right; leftMargin: Style.stepRegion; rightMargin: Style.stepRegion; top: rule.bottom }
                height: Style.space(56)
                readonly property var w: root.sw.windows.find(x => x.id === root.sw.chosen) ?? null
                readonly property var agent: w ? root.agentIn(w.id) : null
                readonly property string wants: root.agentWords(agent)
                Label {
                    id: whole
                    anchors { left: parent.left; right: keys.left; rightMargin: Style.stepBlock; top: parent.top; topMargin: Style.stepItem }
                    text: foot.w ? root.titleOf(foot.w) || root.nameOf(foot.w) : ""
                    elide: Text.ElideMiddle                   // a title says the app at its end, a folder at its start
                }
                Label {
                    anchors { left: whole.left; right: whole.right; top: whole.bottom; topMargin: Style.stepHair }
                    text: [foot.wants, foot.w ? root.placeOf(foot.w) : ""].filter(Boolean).join(" · ")
                    font.pixelSize: Style.caption; font.weight: Font.Normal
                    dim: foot.agent?.state === "waiting" ? 1 : Style.textDim
                    color: foot.agent?.state === "waiting" ? Theme.waitingText : Theme.withAlpha(Theme.foreground, dim)
                }
                Label {
                    id: keys
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    text: Words.tr("Q closes it · Esc stays here")
                    font.pixelSize: Style.micro; font.weight: Font.Normal
                    dim: Style.textFaint
                }
            }
        }
    }

    function nameOf(w) { return owner.nameFor(owner.appOf(w.app_id, w.title)) || Words.tr("A window"); }
    // What is in it, without the app's own name again; nothing while the screen is shared.
    function titleOf(w) {
        const app = nameOf(w);
        if (niri.sharing) return "";
        let t = (w.title ?? "").trim();
        const cut = Math.max(t.lastIndexOf(" — "), t.lastIndexOf(" - "));
        if (cut > 0 && t.slice(cut + 3).toLowerCase().includes(app.toLowerCase())) t = t.slice(0, cut);
        return t.toLowerCase() === app.toLowerCase() || w.app_id === "org.quickshell" ? "" : t;
    }
    // Which workspace, and which screen when there is more than one.
    function placeOf(w) {
        if (sw.minimised.includes(w.id)) return Words.tr("Minimised");
        const s = niri.workspaces.find(x => x.id === w.workspace_id);
        if (!s) return "";
        const on = Quickshell.screens.length > 1 ? Quickshell.screens.find(x => x.name === s.output) : null;
        const place = s.name || Words.tr("Workspace {n}", { n: s.idx });
        return on ? place + " · " + (/^eDP|^LVDS|^DSI/.test(on.name) ? Words.tr("Built-in screen") : on.model || on.name) : place;
    }
    function agentIn(id) { return owner.agents.find(a => a.window === id) ?? null; }
    function agentWords(a) {
        if (!a) return "";
        if (a.state === "waiting") return Words.tr("{agent} waits for you, {time}", { agent: a.name, time: owner.agentFor(Math.max(0, Math.round(Date.now() / 1000 - (a.changed || 0)))) });
        return a.state === "working" ? Words.tr("{agent} is working", { agent: a.name }) : "";
    }
}
