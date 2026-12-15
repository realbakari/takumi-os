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
import Quickshell.Io
import Quickshell.Widgets
import "../Look"
import "../Look/Messages.js" as Messages
import "../Parts"

FocusScope {
    id: view
    required property var core
    required property var notices
    property bool active: false
    implicitWidth: Style.messagesWidth
    // Nothing today still says so under the rule, never a header over an empty space.
    implicitHeight: Math.min(Style.coreSurface, head.height + (all.length === 0 ? emptyWords.implicitHeight + Style.space(28) : list.contentHeight) + Style.space(16) * 2 + Style.space(10))

    property real nowMs: Date.now()
    // notices.jsonl, read each time the view opens: what came before this session.
    property var lines: []
    FileView {
        id: history
        path: view.notices ? view.notices.historyPath : ""
        printErrors: false
        onLoaded: {
            const out = [];
            for (const l of text().split("\n")) { if (!l) continue; try { out.push(JSON.parse(l)); } catch (e) {} }
            view.lines = out;
        }
    }
    readonly property var all: Messages.today(notices?.recent ?? [], lines, notices?.started ?? 0, nowMs, notices?.recentCap ?? 50)
    readonly property var rows: Messages.rows(Messages.groups(all))
    property int current: -1                      // the message chosen, an index into rows
    property int chip: -1                         // its button chosen, or -1 for the message itself
    property string replying: ""                  // the key of the message an answer is being typed for
    property double replyOpened: 0
    readonly property var here: current >= 0 && current < rows.length ? rows[current] : null

    onActiveChanged: {
        if (!active) { replying = ""; return; }
        nowMs = Date.now();
        history.reload();
        chip = -1; replying = "";
        current = Messages.first(rows);
        list.positionViewAtBeginning();
        // Reply on a notice: straight to that message, its line open.
        const n = core.replyTo;
        core.replyTo = null;
        const at = n ? rows.findIndex(r => !r.head && r.n === n) : -1;
        if (at >= 0) { current = at; openReply(rows[at]); list.positionViewAtIndex(at, ListView.Contain); }
        else Qt.callLater(() => view.forceActiveFocus());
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
        if (d) { d.execute(); core.close(); }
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

    // Back to Today, what this is, how many.
    Item {
        id: head
        x: Style.space(16); y: Style.space(16)
        width: parent.width - Style.space(32); height: Style.space(30)
        Pressable {
            id: back
            anchors { left: parent.left; verticalCenter: parent.verticalCenter }
            width: backRow.implicitWidth + Style.space(14); height: Style.space(28); radius: height / 2
            accessibleName: Words.tr("Back to Today")
            onClicked: view.core.today()
            Row {
                id: backRow
                anchors.centerIn: parent
                spacing: Style.space(2)
                Icon { anchors.verticalCenter: parent.verticalCenter; name: "chevron"; size: Style.iconSmall; rotation: 180 }
                Label { anchors.verticalCenter: parent.verticalCenter; text: Words.tr("Today"); font.pixelSize: Style.caption; dim: Style.textDim }
            }
        }
        Label {
            anchors { left: back.right; leftMargin: Style.space(8); right: countLabel.left; rightMargin: Style.space(8); verticalCenter: parent.verticalCenter }
            text: Words.tr("Everything today"); font.pixelSize: Style.subtitle; font.weight: Font.DemiBold
        }
        Label {
            id: countLabel
            anchors { right: parent.right; rightMargin: Style.space(4); verticalCenter: parent.verticalCenter }
            visible: view.all.length > 0   // "0 messages" says nothing the line under the rule does not
            text: Words.n(view.all.length, "1 message", "{n} messages"); elide: Text.ElideNone
            font.pixelSize: Style.caption; dim: Style.textDim
        }
    }
    Rectangle { id: rule; x: head.x; anchors.top: head.bottom; anchors.topMargin: Style.space(8); width: head.width; height: Style.hairline; color: Theme.tint(Style.lineHair) }

    // Nothing yet: the bell, what that means, what do not disturb held back when it did, and the way back.
    Column {
        id: emptyWords
        anchors { top: rule.bottom; topMargin: Style.space(20); horizontalCenter: parent.horizontalCenter }
        width: head.width
        visible: view.all.length === 0
        spacing: Style.space(6)
        Icon { anchors.horizontalCenter: parent.horizontalCenter; name: view.core.quiet ? "bellOff" : "bell"; size: Style.icon; color: Theme.withAlpha(Theme.foreground, Style.textFaint) }
        Label {
            width: parent.width; horizontalAlignment: Text.AlignHCenter
            text: Words.tr("Nothing from your apps today"); dim: Style.textDim
        }
        Label {
            readonly property int held: view.core.noticesHeld ?? 0
            visible: text !== ""
            width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap
            text: held > 0 ? Words.n(held, "Do not disturb held 1 message back", "Do not disturb held {n} messages back")
                : view.core.quiet ? Words.tr("Do not disturb is on; urgent messages still come through") : ""
            font.pixelSize: Style.caption; dim: Style.textDim
        }
        Item { width: 1; height: Style.space(4) }
        Pressable {
            anchors.horizontalCenter: parent.horizontalCenter
            width: todayWords.implicitWidth + Style.space(24); height: Style.space(30); radius: height / 2
            accessibleName: Words.tr("Back to Today"); raised: true; keyboard: true
            onClicked: view.core.today()
            Label { id: todayWords; anchors.centerIn: parent; text: Words.tr("Back to Today"); font.pixelSize: Style.caption }
        }
    }

    ListView {
        id: list
        x: Style.space(10)
        anchors { top: rule.bottom; topMargin: Style.space(6); bottom: parent.bottom; bottomMargin: Style.space(10) }
        width: parent.width - Style.space(20)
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

    // An app: its icon, its name, how many it said.
    Component {
        id: heading
        Item {
            id: group
            readonly property var r: parent ? parent.row : null
            readonly property string path: r ? view.iconOf(r.icon) : ""
            width: list.width; height: Style.sectionHeight + Style.space(6)
            Accessible.role: Accessible.Heading
            Accessible.name: r ? r.app + ", " + r.count : ""
            Row {
                x: Style.space(8); anchors.bottom: parent.bottom; anchors.bottomMargin: Style.space(4)
                spacing: Style.space(8)
                Item {
                    width: group.path !== "" ? Style.restMarkFace : Style.iconSmall; height: width
                    anchors.verticalCenter: parent.verticalCenter
                    AppIcon { size: parent.width; source: group.path; name: group.r ? group.r.app : ""; visible: group.path !== "" }
                    Icon { anchors.centerIn: parent; visible: group.path === ""; name: "bell"; size: Style.iconSmall }
                }
                Label { anchors.verticalCenter: parent.verticalCenter; micro: true; text: group.r ? group.r.app : "" }
                Label { anchors.verticalCenter: parent.verticalCenter; text: group.r ? String(group.r.count) : ""; font.pixelSize: Style.caption; dim: Style.textFaint }
            }
        }
    }
    function iconOf(icon) { return !icon ? "" : (icon.startsWith("/") || icon.includes("://")) ? icon : Quickshell.hasThemeIcon(icon) ? Quickshell.iconPath(icon, true) : ""; }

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
            height: words.implicitHeight + Style.space(16)
            radius: Style.rowRadius
            color: area.pressed ? Theme.tint(Style.fillPressed) : chosen ? Theme.tint(Style.fillCurrent) : area.containsMouse ? Theme.tint(Style.fillHover) : "transparent"
            Accessible.role: Accessible.ListItem
            Accessible.name: r ? [r.summary || r.app, view.firstLine(r.body), r.times > 1 ? Words.tr("{n} times", { n: r.times }) : "", Style.formatTime(new Date(r.at)), r.did].filter(s => s).join(", ") : ""
            // The chosen message's rail, as in the Palette: the only accent on the row.
            Rectangle {
                visible: item.chosen
                x: 0; anchors.verticalCenter: parent.verticalCenter
                width: Style.space(2); height: parent.height - Style.space(16); radius: width / 2
                color: Theme.accent
            }
            MouseArea {
                id: area
                anchors.fill: parent
                hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                onClicked: { view.move(item.at); view.open(item.r); }
            }
            Column {
                id: words
                x: Style.space(12); y: Style.space(8)
                width: parent.width - Style.space(24)
                spacing: Style.space(2)
                Item {
                    width: parent.width; height: title.implicitHeight
                    Label {
                        id: title
                        anchors { left: parent.left; right: when.left; rightMargin: Style.space(10) }
                        text: item.r ? (item.r.summary || item.r.app) : ""; font.weight: Font.DemiBold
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
                    topPadding: Style.space(6)
                    spacing: Style.space(6)
                    Repeater {
                        model: item.bs
                        delegate: Pressable {
                            id: button
                            required property var modelData
                            required property int index
                            readonly property bool picked: item.chosen && view.chip === index
                            width: buttonWord.implicitWidth + Style.space(22); height: Style.space(26)
                            radius: height / 2
                            raised: true
                            accessibleName: modelData.text
                            border.width: picked ? Style.hairline : 0
                            border.color: Theme.accentTint(Style.rimLit)
                            onClicked: { view.move(item.at); view.press(item.r, modelData); }
                            Label { id: buttonWord; anchors.centerIn: parent; text: button.modelData.text; font.pixelSize: Style.caption; font.weight: Font.DemiBold }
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
                        selectionColor: Theme.accentTint(0.35)
                        font.family: Style.uiFamily; font.pixelSize: Style.body
                        Component.onCompleted: if (item.answering) view.replyField = field
                        Connections { target: item; function onAnsweringChanged() { if (item.answering) { field.text = ""; view.replyField = field; } } }
                        Label {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: field.text === ""
                            text: Words.tr("{prompt} · Enter sends", { prompt: item.r?.n?.inlineReplyPlaceholder || Words.tr("Reply to {app}", { app: item.r ? item.r.app : "" }) })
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
