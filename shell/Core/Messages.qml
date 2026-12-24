// Everything today: what your apps said since midnight, the Core grown from Today's "Earlier". Grouped by app,
// the app that spoke last first, each app's messages newest first (Look/Messages.js). A message still open keeps
// its app's buttons; one that takes an answer has Reply, which opens a line to type it in place; a one-time code
// has Copy code for as long as it can still work (the code itself is never drawn). One no longer open is what it
// said, and a press opens its app. Up and Down go through the messages, Left and Right through a message's
// buttons, Enter presses (with none chosen, what a press on the message does), Ctrl+C copies its code, Esc goes
// back to Today. Typing anything else opens the Palette. Nothing here animates as you move: you do it often.
// See docs/notifications.md.
import QtQuick
import Quickshell
import Quickshell.Widgets
import "../Look"
import "../Look/Messages.js" as Messages
import "../Look/Apart.js" as Apart
import "../Parts"

FocusScope {
    id: view
    required property var core
    required property var notices
    property bool active: false
    property int most: Style.coreSurface   // the room it has on this screen (Core.qml)
    implicitWidth: Style.deckWidth
    // Nothing today still says so under the head, never a header over an empty space.
    implicitHeight: Math.min(most, Style.stepBlock + head.height + (all.length === 0 ? emptyWords.implicitHeight + 2 * Style.stepRegion : Style.stepTight + list.contentHeight + Style.stepBlock))

    property real nowMs: Date.now()
    readonly property var all: notices?.today(nowMs) ?? []
    readonly property var rows: Messages.rows(Messages.groups(all))
    property int current: -1                      // the message chosen, an index into rows
    property int chip: -1                         // its button chosen, or -1 for the message itself
    property string replying: ""                  // the key of the message an answer is being typed for
    property double replyOpened: 0
    readonly property var here: current >= 0 && current < rows.length ? rows[current] : null

    onActiveChanged: {
        if (!active) { replying = ""; return; }
        nowMs = Date.now();
        notices?.recall();
        chip = -1; replying = "";
        current = Messages.first(rows);
        list.positionViewAtBeginning();
        // Reply on a notice: straight to that message, its line open.
        const n = core.replyTo;
        core.replyTo = null;
        const at = n ? rows.findIndex(r => !r.head && r.n === n) : -1;
        if (at >= 0) { current = at; openReply(rows[at]); list.positionViewAtIndex(at, ListView.Contain); }
        else Qt.callLater(() => { if (view.active) view.forceActiveFocus(); });
    }
    Timer { interval: 30000; repeat: true; running: view.active; onTriggered: view.nowMs = Date.now() }

    // A message's buttons, in order: Reply, the app's own (three at most), Copy code.
    function buttons(r) {
        if (!r || r.head) return [];
        const out = [];
        let n = null;
        try { n = r.n ?? null; } catch (e) { n = null; }
        if (n) {
            if (n.hasInlineReply === true) out.push({ id: "inline-reply", text: Words.tr("Reply") });
            const own = core.listOf(n.actions).map(a => ({ id: String(a.identifier ?? ""), text: core.plain(a.text) }))
                .filter(a => a.id !== "default" && a.id !== "inline-reply" && a.text !== "").slice(0, 3);
            for (const a of own) out.push(a);
        }
        if (Messages.copyable(r, nowMs, Style.codeKeep)) out.push({ id: "copy", text: Words.tr("Copy code") });
        return out;
    }
    function press(r, b) {
        if (!r || !b) return;
        if (b.id === "copy") notices.copyCode(r);
        else if (b.id === "inline-reply") openReply(r);
        else notices.invoke(r, b.id);
        chip = -1;
    }
    // A press on the message: its app's default action (the app comes forward at it); with none, the app's
    // window comes forward if it has one open (Messages.senderWindow), else the app opens.
    function open(r) {
        if (!r || r.head) return;
        if (notices.invoke(r, "default")) { core.close(); return; }
        const w = Messages.senderWindow(core.niri ? core.niri.windows : [], r.app, r.entry);
        if (w) { core.niri.focusWindow(w.id); core.close(); return; }
        const d = DesktopEntries.heuristicLookup(r.app);
        if (d) { Quickshell.execDetached(Apart.argv(["gtk-launch", d.id])); core.close(); }
    }
    function openReply(r) { replying = r.key; replyOpened = Date.now(); Qt.callLater(() => { const f = view.replyField; if (f) f.forceActiveFocus(); }); }
    function closeReply() { replying = ""; view.forceActiveFocus(); }
    property Item replyField: null
    function move(to) {
        if (to < 0) return;
        current = to; chip = -1;
        if (replying !== "" && rows[to]?.key !== replying) replying = "";
        list.positionViewAtIndex(to, ListView.Contain);
    }

    Keys.onPressed: event => {
        const bs = buttons(here);
        switch (event.key) {
        case Qt.Key_Escape: core.today(); break;
        case Qt.Key_Down: move(Messages.step(rows, current, 1)); break;
        case Qt.Key_Up: move(Messages.step(rows, current, -1)); break;
        case Qt.Key_Home: move(Messages.first(rows)); break;
        case Qt.Key_End: move(Messages.last(rows)); break;
        case Qt.Key_Right: case Qt.Key_Tab: if (bs.length) chip = Math.min(bs.length - 1, chip + 1); break;
        case Qt.Key_Left: case Qt.Key_Backtab: chip = Math.max(-1, chip - 1); break;
        case Qt.Key_Return: case Qt.Key_Enter: if (chip >= 0 && chip < bs.length) press(here, bs[chip]); else open(here); break;
        case Qt.Key_Copy: if (bs.some(b => b.id === "copy")) notices.copyCode(here); break;
        default:
            if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_C) { if (bs.some(b => b.id === "copy")) notices.copyCode(here); break; }
            if (event.text.length === 1 && event.text > " " && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))) { core.search(event.text); break; }
            return;
        }
        event.accepted = true;
    }

    DeckHead {
        id: head
        x: Style.stepBlock; y: Style.stepBlock
        width: parent.width - 2 * Style.stepBlock
        title: Words.tr("Everything today"); back: Words.tr("Back to Today")
        onReturned: view.core.today()
        Label {
            visible: view.all.length > 0   // "0 messages" says nothing the line under the head does not
            text: Words.n(view.all.length, "1 message", "{n} messages"); elide: Text.ElideNone
            font.pixelSize: Style.caption; dim: Style.textDim
        }
    }

    // Nothing yet: the bell, what that means, and what do not disturb held back when it did.
    Column {
        id: emptyWords
        anchors { top: head.bottom; topMargin: Style.stepRegion; horizontalCenter: parent.horizontalCenter }
        width: head.width
        visible: view.all.length === 0
        spacing: Style.stepSnug
        Icon { anchors.horizontalCenter: parent.horizontalCenter; name: view.core.quiet ? "bellOff" : "bell"; size: Style.icon; color: Theme.withAlpha(Theme.foreground, Style.textFaint) }
        Label {
            width: parent.width; horizontalAlignment: Text.AlignHCenter
            text: Words.tr("Nothing from your apps today"); dim: Style.textDim
        }
        Centred {
            readonly property int held: view.core.noticesHeld ?? 0
            visible: text !== ""
            width: parent.width
            text: held > 0 ? Words.n(held, "Do not disturb held 1 message back", "Do not disturb held {n} messages back")
                : view.core.quiet ? Words.tr("Do not disturb is on; urgent messages still come through") : ""
            font.pixelSize: Style.caption; dim: Style.textDim
        }
    }

    // A hairline under the head once the list has gone under it.
    Rectangle { visible: list.contentY > list.originY + 1; x: head.x; anchors.bottom: list.top; width: head.width; height: Style.hairline; color: Theme.tint(Style.lineHair); z: 1 }
    ListView {
        id: list
        x: Style.stepBlock
        anchors { top: head.bottom; topMargin: Style.stepTight; bottom: parent.bottom }
        bottomMargin: Style.stepBlock
        width: parent.width - 2 * Style.stepBlock
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: view.rows
        spacing: Style.rowGap
        // Moving through the list is done many times an hour: the selection jumps, it does not travel.
        highlightFollowsCurrentItem: false
        delegate: Loader {
            required property var modelData
            required property int index
            width: list.width
            sourceComponent: modelData.head ? heading : message
            readonly property var row: modelData
            readonly property int at: index
        }
    }

    // An app: its icon, its name, how many it said when it said more than one thing.
    Component {
        id: heading
        Item {
            id: group
            readonly property var r: parent ? parent.row : null
            readonly property string path: r ? Faces.find(r.icon) || Faces.iconOf(r.entry || r.app) : ""
            readonly property string name: Faces.sender(r?.app)
            width: list.width; height: Style.rowHeightCompact
            Accessible.role: Accessible.Heading
            Accessible.name: r ? name + ", " + r.count : ""
            Row {
                x: Style.stepGroup - Math.round(Style.sectionHeight * Style.platePad)   // the plate itself, not the air round it, on the edge
                anchors.bottom: parent.bottom; anchors.bottomMargin: Style.stepTight
                spacing: Style.stepItem
                AppIcon { anchors.verticalCenter: parent.verticalCenter; size: Style.sectionHeight; source: group.path; name: group.name }
                Label { anchors.verticalCenter: parent.verticalCenter; micro: true; text: group.name }
                Label { anchors.verticalCenter: parent.verticalCenter; visible: text !== ""; text: group.r && group.r.count > 1 ? String(group.r.count) : ""; font.pixelSize: Style.micro; dim: Style.textFaint }
            }
        }
    }

    // A message: what it said, when, and what can still be done with it.
    Component {
        id: message
        Rectangle {
            id: item
            readonly property var r: parent ? parent.row : null
            readonly property int at: parent ? parent.at : -1
            readonly property bool chosen: at === view.current
            readonly property var bs: view.buttons(r)
            readonly property bool live: !!r && r.n !== null && r.n !== undefined
            readonly property bool answering: !!r && view.replying === r.key
            width: list.width
            height: words.implicitHeight + 2 * Style.stepItem
            radius: Style.rowRadius
            color: area.pressed ? Theme.tint(Style.fillPressed) : chosen ? Theme.accentTint(Style.fillSelected) : area.containsMouse ? Theme.tint(Style.fillHover) : "transparent"
            Accessible.role: Accessible.ListItem
            Accessible.name: r ? [r.urgent ? Words.tr("Urgent") : "", r.summary || Faces.sender(r.app), view.firstLine(r.body), r.times > 1 ? Words.tr("{n} times", { n: r.times }) : "", Style.formatTime(new Date(r.at)), r.did].filter(s => s).join(", ") : ""
            RowRail { visible: item.chosen }
            MouseArea {
                id: area
                anchors.fill: parent
                hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                onClicked: { view.move(item.at); view.open(item.r); }
            }
            Column {
                id: words
                x: Style.stepGroup; y: Style.stepItem
                width: parent.width - 2 * Style.stepGroup
                spacing: Style.stepHair
                Item {
                    width: parent.width; height: title.implicitHeight
                    // What an app called urgent keeps its mark here: a message that waits on you.
                    Icon {
                        id: mark
                        visible: item.r?.urgent === true
                        anchors.verticalCenter: title.verticalCenter
                        name: "warn"; size: Style.iconSmall; color: Theme.waiting
                    }
                    Label {
                        id: title
                        anchors { left: mark.visible ? mark.right : parent.left; leftMargin: mark.visible ? Style.stepSnug : 0; right: when.left; rightMargin: Style.stepItem }
                        text: item.r ? (item.r.summary || Faces.sender(item.r.app)) : ""; font.weight: Font.DemiBold
                    }
                    Label {
                        id: when
                        anchors { right: parent.right; baseline: title.baseline }
                        // The same message said again: how many times, beside when it last came.
                        text: item.r ? (item.r.times > 1 ? Words.tr("{n} times", { n: item.r.times }) + " · " : "") + Style.formatTime(new Date(item.r.at)) : ""
                        font.pixelSize: Style.caption; dim: Style.textMicro
                    }
                }
                Label {
                    width: parent.width
                    visible: text !== ""
                    text: item.r ? view.plainBody(item.r.body) : ""
                    font.pixelSize: Style.caption; dim: Style.textDim
                    wrapMode: Text.Wrap; maximumLineCount: 2
                }
                // What was done to it, in words, once it is done.
                Label {
                    visible: text !== ""
                    text: item.r?.did ?? ""
                    font.pixelSize: Style.caption; dim: Style.textFaint
                }
                Flow {
                    visible: item.bs.length > 0
                    width: parent.width
                    topPadding: Style.stepSnug
                    spacing: Style.stepSnug
                    Repeater {
                        model: item.bs
                        delegate: DeckButton {
                            required property var modelData
                            required property int index
                            on: item.chosen && view.chip === index
                            text: modelData.text
                            activeFocusOnTab: false                    // the list's own keys go through them
                            onClicked: { view.move(item.at); view.press(item.r, modelData); }
                        }
                    }
                }
                // An answer typed in place: Enter sends it, Esc closes the line.
                Rectangle {
                    visible: item.answering && item.live
                    width: parent.width; height: Style.space(36)
                    radius: Style.slotRadius
                    color: Theme.tint(Style.fillField)
                    border.width: Style.hairline; border.color: Theme.tint(Style.lineHair)
                    TextInput {
                        id: field
                        anchors { fill: parent; leftMargin: Style.space(12); rightMargin: Style.space(12) }
                        verticalAlignment: TextInput.AlignVCenter
                        clip: true
                        color: Theme.foreground
                        selectionColor: Theme.accentTint(Style.fillSelection)
                        selectedTextColor: Theme.foreground
                        cursorDelegate: Caret {}
                        font.family: Style.uiFamily; font.pixelSize: Style.body
                        Component.onCompleted: if (item.answering) view.replyField = field
                        Connections { target: item; function onAnsweringChanged() { if (item.answering) { field.text = ""; view.replyField = field; } } }
                        Label {
                            x: Style.hintPast
                            width: field.width - x
                            anchors.verticalCenter: parent.verticalCenter
                            visible: field.text === ""
                            text: Words.tr("{prompt} · Enter sends", { prompt: item.r?.n?.inlineReplyPlaceholder || Words.tr("Reply to {app}", { app: Faces.sender(item.r?.app) }) })
                            font.pixelSize: Style.body; dim: Style.textFaint
                        }
                        Keys.onPressed: event => {
                            if (event.key === Qt.Key_Escape) { view.closeReply(); event.accepted = true; }
                            else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                                event.accepted = true;
                                // The Enter that opened the line, pressed twice, does not send anything.
                                if (Date.now() - view.replyOpened < Style.answerGuard) return;
                                if (view.notices.reply(item.r, field.text)) { field.text = ""; view.closeReply(); }
                            }
                            else if (event.key === Qt.Key_Up || event.key === Qt.Key_Down) { view.closeReply(); view.move(Messages.step(view.rows, view.current, event.key === Qt.Key_Down ? 1 : -1)); event.accepted = true; }
                        }
                    }
                }
            }
        }
    }
    function plainBody(text) { return core.plain(text).split("\n").map(s => s.trim()).filter(s => s !== "").join("\n"); }
    function firstLine(text) { return core.firstLine(text); }
}
