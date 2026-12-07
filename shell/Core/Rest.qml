// The Core at rest: what you are in, where you are, what is playing, the time, and how the computer is.
// Each part shows only when it has something to say; nothing stands in for an empty place. Every part you
// can press is a segment that lights under the pointer and gives a little when pressed. See docs/shell.md.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import Quickshell.Services.Mpris
import Quickshell.Services.SystemTray
import "../Look"
import "../Look/Strip.js" as Strip
import "../Parts"
import "../Setup" as Setup

Item {
    id: rest
    required property var niri
    required property var poll
    required property string output
    required property real screenWidth
    property var core: null                // for the messages held back while do not disturb is on
    // A conversation working while the Core is closed (Open.qml): what it is doing now, and whose it is.
    property string working: ""
    property string workingTitle: ""
    property string workingIcon: "cmd"
    signal openRequested()
    signal searchRequested(string text)
    signal quickRequested()
    signal todayRequested()

    implicitWidth: row.implicitWidth + Style.corePadLeft + Style.corePadRight
    implicitHeight: Style.coreHeight
    width: implicitWidth
    height: implicitHeight

    // Each screen shows its own: the window its workspace is on, that window's app, and its title without
    // the app's name repeated at the end ("… — Mozilla Firefox").
    readonly property var workspace: niri.activeWorkspace(output)
    readonly property var window: workspace && workspace.active_window_id != null
        ? niri.windows.find(w => w.id === workspace.active_window_id) ?? null : null
    readonly property var app: window ? (DesktopEntries.byId(window.app_id ?? "") ?? DesktopEntries.heuristicLookup(window.app_id ?? "")) : null
    // Takumi's own app icons (lib/theme.sh draws them into icons/Takumi): the Core at rest shows the same
    // one the Palette does. Qt reads its icon theme once at start, so the files are named here directly;
    // the list is read again whenever the theme is applied, which redraws them.
    readonly property string ownIconDir: Quickshell.env("HOME") + "/.local/share/icons/Takumi/scalable/apps"
    property var ownIcons: ({})
    Process {
        id: ownIconList
        running: true
        command: ["ls", rest.ownIconDir]
        stdout: StdioCollector {
            onStreamFinished: {
                const found = {};
                for (const f of this.text.split("\n")) if (f.endsWith(".svg")) found[f.slice(0, -4)] = true;
                rest.ownIcons = found;
            }
        }
    }
    Connections { target: Theme; function onRevisionChanged() { if (!ownIconList.running) ownIconList.running = true; } }
    // An app's icon, found as the Palette's app grid finds it: Takumi's own drawing, else the icon its .desktop
    // file names, else one named like the app; "" when the icon theme has none (a name it lacks draws a
    // checkerboard, so iconPath is asked to check).
    function entryOf(appId) { return appId ? (DesktopEntries.byId(appId) ?? DesktopEntries.heuristicLookup(appId)) : null; }
    function iconFor(appId, entry) {
        const e = entry === undefined ? entryOf(appId) : entry;
        // The theme's revision rides along so a redrawn icon is read again, not taken from the picture cache.
        for (const n of [e?.icon ?? "", appId ?? ""]) if (n && ownIcons[n]) return "file://" + ownIconDir + "/" + n + ".svg#" + Theme.revision;
        if (e?.icon) return Quickshell.iconPath(e.icon, true);
        return appId ? Quickshell.iconPath(appId, true) : "";
    }
    readonly property string appIconSource: iconFor(window?.app_id ?? "", app)
    // Takumi's own word for an app it ships whose name means nothing to a newcomer.
    readonly property var ownNames: ({ "foot": "Terminal", "footclient": "Terminal" })
    function nameFor(appId, entry) {
        const e = entry === undefined ? entryOf(appId) : entry;
        return ownNames[appId ?? ""] ?? e?.name ?? appId ?? "";
    }
    readonly property string appName: nameFor(window?.app_id ?? "", app)
    readonly property string title: {
        let t = (window?.title ?? "").trim();
        const cut = Math.max(t.lastIndexOf(" — "), t.lastIndexOf(" - "));
        if (cut > 0 && appName && t.slice(cut + 3).toLowerCase().includes(appName.toLowerCase())) t = t.slice(0, cut);
        return t.toLowerCase() === appName.toLowerCase() ? "" : t;
    }
    // The strip's marks (Look/Strip.js): one per column, left to right, then the windows floating over it;
    // as many as there is room for, the current one always among them.
    readonly property var marks: Strip.marks(niri.windows, workspace)
    readonly property var markSpan: Strip.span(marks, Style.restMarks)
    readonly property var shownMarks: marks.slice(markSpan.first, markSpan.last)

    // A mark's menu (Core/WindowMenu.qml draws it above the capsule, where the word under the pointer goes).
    // It holds the window it was opened on; it closes when that window does, when a choice is made, when the
    // mark is pressed again, and a moment after the pointer leaves it and its mark.
    property var menuMark: null
    property real menuX: 0                 // the middle of its mark, in the capsule's coordinates, when it opened
    readonly property var menuDestinations: menuMark ? Strip.destinations(niri.workspaces, output, workspace?.id ?? -1) : []
    // The window changes under its menu: closed, the menu goes; floated or put back, the menu says so.
    onMarksChanged: {
        if (!menuMark) return;
        const w = niri.windows.find(x => x.id === menuMark.windowId);
        if (!w || w.workspace_id !== workspace?.id) { closeMenu(); return; }
        if (!!w.is_floating !== menuMark.floating || (w.title ?? "") !== menuMark.title)
            menuMark = Object.assign({}, menuMark, { floating: !!w.is_floating, title: w.title ?? "" });
    }
    function openMenu(mark, item) {
        if (menuMark && menuMark.windowId === mark.windowId) { closeMenu(); return; }
        peekFrom = null;
        menuX = item.mapToItem(rest, item.width / 2, 0).x;
        menuMark = mark;
    }
    function closeMenu() { menuLinger.stop(); menuMark = null; }
    // The pointer on the menu or its mark keeps it; away from both a moment, it goes (it has no keyboard: the
    // Core at rest never takes the keys from your window).
    function menuHover(on) { if (on) menuLinger.stop(); else if (menuMark) menuLinger.restart(); }
    Timer { id: menuLinger; interval: Style.menuLinger; onTriggered: rest.closeMenu() }
    // What a mark's menu does, through takumi window act (commands/window/act): niri asked by the window's id.
    // A move says where the window went, since it leaves the strip you are looking at.
    function act(verb, mark, dest) {
        closeMenu();
        if (!mark) return;
        Quickshell.execDetached(["takumi", "window", "act", verb, String(mark.windowId)].concat(dest ? [dest.ref] : []));
        if (verb === "move" && dest && core)
            core.notice("apps", nameFor(mark.appId) + " moved to " + (dest.label === "New" ? "a new workspace" : /^\d+$/.test(dest.label) ? "workspace " + dest.label : dest.label), "", -1);
    }
    // Workspaces worth showing: the one you are on, every one with a window, and every one you named (a named
    // workspace stays when it is empty: takumi window name).
    readonly property var spaces: niri.workspacesOn(output).filter(w => w.is_active || w.active_window_id != null || !!w.name)
    // What is playing, or paused with a song still in it.
    readonly property var player: {
        const ps = Mpris.players.values;
        return ps.find(p => p.isPlaying) ?? ps.find(p => (p.trackTitle ?? "") !== "") ?? null;
    }
    // The network in words, only when something is in the way.
    readonly property string netWords: poll.link === "none" ? "Offline"
        : poll.connectivity === "portal" ? "Sign in"
        : (poll.connectivity === "limited" || poll.connectivity === "none") ? "No internet" : ""
    // The same, all of it in words, for the word above the status marks.
    readonly property string statusWords: {
        const parts = [];
        if (poll.dnd) parts.push("Do not disturb" + (core && core.noticesHeld > 0 ? " · " + core.noticesHeld + " held" : ""));
        if (poll.updateReady) parts.push("Update ready, restart to use it");
        else if (poll.updates > 0) parts.push(poll.updates + (poll.updates === 1 ? " update" : " updates") + " waiting");
        if (poll.micMuted) parts.push("Microphone off");
        if (poll.awake) parts.push("Staying awake");
        if (poll.nightLight) parts.push("Night light");
        if (poll.remote > 0) parts.push(poll.remote > 1 ? "Someone is using this screen" : "Remote help on");
        else if (niri.sharing) parts.push(niri.shareWords);
        if (poll.link === "wifi") parts.push("Wi-Fi " + (netWords ? "· " + netWords.toLowerCase() : ["weak", "good", "strong"][Math.max(0, poll.bars - 1)]));
        else if (poll.link === "wired") parts.push("Wired" + (netWords ? " · " + netWords.toLowerCase() : ""));
        else parts.push("Offline");
        if (poll.vpn) parts.push((poll.vpnConnecting ? "Connecting VPN " : "VPN ") + poll.vpn);
        if (poll.battery >= 0) parts.push((poll.charging ? "Charging " : "Battery ") + poll.battery + "%");
        if (poll.volume >= 0) parts.push(poll.muted ? "Muted" : "Sound " + poll.volume + "%");
        return parts.join(" · ");
    }

    // One thing moves at a time. When several live states are true, the most important one gets the motion
    // and the rest hold still: a recording, then dictation, then a conversation working, then a VPN
    // connecting, then the song. The emblem breathes only when none of them moves.
    readonly property string speaking: poll.recording ? "recording"
        : poll.dictating ? "dictating"
        : working !== "" ? "working"
        : (poll.vpn !== "" && poll.vpnConnecting) ? "vpn"
        : player?.isPlaying ? "media" : ""

    // The word above the Core (Core.qml) says what the mark under the pointer means. Leaving a mark keeps
    // its word a moment, so moving along the Core changes the word instead of hiding it.
    property var peekFrom: null
    function hover(item, on) {
        if (on) { peekFrom = item; peekLeave.stop(); }
        else if (peekFrom === item) peekLeave.restart();
    }
    Timer { id: peekLeave; interval: 120; onTriggered: rest.peekFrom = null }
    readonly property string peekText: peekFrom ? (peekFrom.hint ?? "") : ""
    // Mapped again whenever the row's layout moves (the 0 * terms only make the binding listen to them).
    readonly property real peekX: peekFrom ? peekFrom.mapToItem(rest, peekFrom.width / 2, 0).x + 0 * (row.width + peekFrom.x + peekFrom.width) : 0

    component Separator: Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: 1; height: Style.space(16); color: Theme.tint(Style.lineHair)
    }
    // "+3" at an end of the strip's marks: windows left out that way; a press goes to the nearest of them.
    component Overflow: Rectangle {
        id: more
        property int count: 0
        property var target: null          // the nearest mark left out on this side
        anchors.verticalCenter: parent.verticalCenter
        visible: count > 0
        width: moreWord.implicitWidth + Style.space(10); height: Style.restMark; radius: Style.slotRadius
        color: moreArea.containsMouse ? Theme.tint(Style.fillHover) : "transparent"
        readonly property string hint: count + (count === 1 ? " more window" : " more windows") + " this way"
        Accessible.role: Accessible.Button
        Accessible.name: hint
        Label { id: moreWord; anchors.centerIn: parent; text: "+" + more.count; font.pixelSize: Style.restSmall; dim: Style.textMicro }
        MouseArea {
            id: moreArea
            anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
            onContainsMouseChanged: rest.hover(more, containsMouse)
            onClicked: if (more.target) rest.niri.focusWindow(more.target.windowId)
        }
    }

    Row {
        id: row
        x: Style.corePadLeft
        anchors.verticalCenter: parent.verticalCenter
        spacing: Style.space(4)

        // The emblem opens the Core and gives a little when pressed. It is the companion's face, and it
        // breathes, very slowly, while nothing else at rest is moving (Parts/Face.qml, docs/voice.md).
        Item {
            anchors.verticalCenter: parent.verticalCenter
            width: Style.emblemCore; height: Style.emblemCore
            Face {
                anchors.centerIn: parent
                breathing: rest.speaking === ""
                size: Style.emblemCore
                scale: emblemArea.pressed ? Style.press : 1
                Behavior on scale { NumberAnimation { duration: Style.quick; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.easeOut } }
            }
            MouseArea {
                id: emblemArea
                property string hint: "Search apps, settings and files"
                anchors.fill: parent; anchors.margins: -Style.space(4)
                hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                onClicked: rest.openRequested()
                onContainsMouseChanged: rest.hover(emblemArea, containsMouse)
            }
        }

        Item { width: Style.space(4); height: 1 }

        // What you are in: the app and its window's title. A press opens the Core on that app: its windows,
        // and everything else about it.
        Segment {
            id: appSeg
            visible: rest.window !== null
            hint: "Search " + rest.appName
            onHoveredChanged: rest.hover(appSeg, hovered)
            onClicked: rest.searchRequested(rest.appName)
            IconImage {
                anchors.verticalCenter: parent.verticalCenter
                implicitSize: Style.restAppIcon
                source: rest.appIconSource
                visible: source != ""
            }
            Label { anchors.verticalCenter: parent.verticalCenter; font.pixelSize: Style.restText; text: rest.appName; font.weight: Font.DemiBold }
            Label { anchors.verticalCenter: parent.verticalCenter; font.pixelSize: Style.restText;
                visible: text !== ""
                text: rest.title
                dim: Style.textDim
                width: Math.min(implicitWidth, Math.min(Style.restTitle, rest.screenWidth * 0.2))
            }
        }
        // The strip, when it holds more than one window: a mark per column, the app's own icon, small, then the
        // windows floating over it after a hairline. The one you are in sits on a faint wash, never in a colour:
        // the accent stays for what asks to be looked at. A press goes to the window, the middle button closes
        // it, the right button opens its menu. Focus moves here many times an hour, so nothing animates when it
        // does. More than Style.restMarks: the run around the current one, and a count at each end that goes to
        // the nearest window left out. The wheel goes along the strip.
        Row {
            id: strip
            visible: rest.window !== null && rest.marks.length > 1
            anchors.verticalCenter: parent.verticalCenter
            leftPadding: Style.space(2)
            spacing: Style.space(2)
            WheelHandler {
                property real acc: 0
                onWheel: event => {
                    acc += event.angleDelta.y;
                    if (Math.abs(acc) >= 120) { rest.niri.action([acc > 0 ? "focus-column-left" : "focus-column-right"]); acc = 0; }
                }
            }
            Overflow { count: rest.markSpan.before; target: rest.marks[rest.markSpan.first - 1] ?? null }
            Repeater {
                // By count, each mark read by its place: a window's title changing (a terminal does it every
                // second) rewrites the list, and must not remake the marks under the pointer.
                model: rest.shownMarks.length
                delegate: Row {
                    id: markCell
                    required property int index
                    readonly property var mk: rest.shownMarks[index] ?? ({ windowId: -1, appId: "", title: "", focused: false, floating: false, count: 1 })
                    readonly property var prev: index > 0 ? rest.shownMarks[index - 1] : null
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: Style.space(2)
                    // Floating windows come after the columns, a hairline between.
                    Rectangle {
                        visible: markCell.mk.floating && !!markCell.prev && !markCell.prev.floating
                        anchors.verticalCenter: parent.verticalCenter
                        width: 1; height: Style.space(14); color: Theme.tint(Style.lineHair)
                    }
                    Rectangle {
                        id: mark
                        readonly property var entry: rest.entryOf(markCell.mk.appId)
                        readonly property string name: rest.nameFor(markCell.mk.appId, entry)
                        readonly property string source: rest.iconFor(markCell.mk.appId, entry)
                        readonly property bool menuOn: rest.menuMark !== null && rest.menuMark.windowId === markCell.mk.windowId
                        readonly property string hint: {
                            const m = markCell.mk, t = (m.title || "").trim();
                            return [name || "A window", t && t.toLowerCase() !== name.toLowerCase() ? t : "",
                                    m.floating ? "floating" : m.count > 1 ? m.count + " in this column" : ""].filter(s => s).join(" · ");
                        }
                        Accessible.role: Accessible.Button
                        Accessible.name: hint + (markCell.mk.focused ? ", current" : "")
                        Accessible.onPressAction: rest.niri.focusWindow(markCell.mk.windowId)
                        anchors.verticalCenter: parent.verticalCenter
                        width: Style.restMark; height: Style.restMark; radius: Style.slotRadius
                        color: markArea.pressed ? Theme.tint(Style.fillPressed)
                             : markCell.mk.focused || mark.menuOn ? Theme.tint(Style.fillCurrent)
                             : markArea.containsMouse ? Theme.tint(Style.fillHover) : "transparent"
                        scale: markArea.pressed ? Style.press : 1
                        Behavior on scale { NumberAnimation { duration: Style.quick; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.easeOut } }
                        IconImage {
                            id: markIcon
                            anchors.centerIn: parent
                            implicitSize: Style.restMarkIcon
                            source: mark.source
                            visible: mark.source !== ""
                            // The windows you are not in step back a little; the one you are in is whole.
                            opacity: markCell.mk.focused || markArea.containsMouse ? 1 : Style.markRest
                        }
                        // No icon anywhere: the app's first letter, as quiet as an icon would be.
                        Label {
                            anchors.centerIn: parent
                            visible: !markIcon.visible
                            text: (mark.name || "?").charAt(0).toUpperCase()
                            font.pixelSize: Style.restSmall; font.weight: Font.DemiBold
                            dim: markCell.mk.focused ? 0.92 : Style.textMicro
                        }
                        MouseArea {
                            id: markArea
                            anchors.fill: parent
                            scale: 1 / mark.scale
                            hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                            onContainsMouseChanged: { if (mark.menuOn) rest.menuHover(containsMouse); else rest.hover(mark, containsMouse); }
                            onClicked: mouse => {
                                const m = markCell.mk;
                                if (mouse.button === Qt.RightButton) rest.openMenu(m, mark);
                                else if (mouse.button === Qt.MiddleButton) rest.act("close", m, null);
                                else { rest.closeMenu(); rest.niri.focusWindow(m.windowId); }
                            }
                        }
                    }
                }
            }
            Overflow { count: rest.markSpan.after; target: rest.marks[rest.markSpan.last] ?? null }
        }
        // Nothing open: the way in, in words.
        Segment {
            id: searchSeg
            visible: rest.window === null
            hint: "Search apps, settings and files"
            onHoveredChanged: rest.hover(searchSeg, hovered)
            onClicked: rest.openRequested()
            Icon { anchors.verticalCenter: parent.verticalCenter; name: "search"; size: Style.restIcon }
            Label { anchors.verticalCenter: parent.verticalCenter; font.pixelSize: Style.restText; text: "Search"; dim: Style.textDim }
        }

        // Workspaces by number, or by the name you gave one, when there is more than one to go to. The wheel over
        // them goes up and down.
        Row {
            visible: rest.spaces.length > 1
            anchors.verticalCenter: parent.verticalCenter
            leftPadding: Style.space(4)
            spacing: Style.space(4)
            WheelHandler {
                property real acc: 0
                onWheel: event => {
                    acc += event.angleDelta.y;
                    if (Math.abs(acc) >= 120) { rest.niri.action([acc > 0 ? "focus-workspace-up" : "focus-workspace-down"]); acc = 0; }
                }
            }
            Repeater {
                model: rest.spaces
                delegate: Rectangle {
                    required property var modelData
                    anchors.verticalCenter: parent.verticalCenter
                    // A number is a round slot; a name is a capsule as wide as its word.
                    width: Math.max(Style.restSlot, slotWord.implicitWidth + (modelData.name ? Style.space(14) : 0)); height: Style.restSlot; radius: height / 2
                    color: modelData.is_active ? Theme.accent : Theme.tint(slotArea.containsMouse ? Style.fillHover * 3 : 0.07)
                    scale: slotArea.pressed ? Style.press : 1
                    Behavior on color { ColorAnimation { duration: Style.quick } }
                    Behavior on scale { NumberAnimation { duration: Style.quick } }
                    Label {
                        id: slotWord
                        anchors.centerIn: parent
                        text: modelData.name || String(modelData.idx)
                        font.pixelSize: Style.restSmall; font.weight: Font.DemiBold
                        color: modelData.is_active ? Theme.background : Theme.withAlpha(Theme.foreground, Style.textDim)
                    }
                    MouseArea { id: slotArea; anchors.fill: parent; anchors.margins: -Style.space(2); hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: rest.niri.focusWorkspace(modelData.idx) }
                }
            }
        }

        // What is playing: three bars in a quiet ink that move while it plays and nothing more important is moving
        // (still when drawing in software), the play mark while it is paused. A press plays or pauses it.
        Segment {
            id: mediaSeg
            visible: rest.player !== null
            hint: (rest.player?.identity || "Music") + (rest.player?.isPlaying ? " · press to pause" : " · press to play")
            onHoveredChanged: rest.hover(mediaSeg, hovered)
            onClicked: if (rest.player?.canTogglePlaying) rest.player.togglePlaying()
            Item {
                anchors.verticalCenter: parent.verticalCenter
                width: Style.restIcon; height: Style.restIcon
                Icon { visible: !rest.player?.isPlaying; name: "play"; size: Style.restIcon; color: Theme.withAlpha(Theme.foreground, Style.textDim) }
                Row {
                    visible: !!rest.player?.isPlaying
                    anchors.centerIn: parent
                    height: Style.space(14)
                    spacing: Style.space(2.5)
                    Repeater {
                        model: [0.55, 1.0, 0.7]
                        delegate: Rectangle {
                            required property real modelData
                            required property int index
                            anchors.bottom: parent.bottom
                            width: Style.space(3); radius: width / 2
                            height: parent.height * modelData
                            color: Theme.withAlpha(Theme.foreground, Style.textDim)
                            SequentialAnimation on height {
                                running: rest.speaking === "media" && Style.continuousMotion
                                loops: Animation.Infinite
                                NumberAnimation { to: Style.space(14) * (0.25 + 0.2 * index); duration: 260 + index * 90; easing.type: Easing.InOutSine }
                                NumberAnimation { to: Style.space(14) * (1.0 - 0.15 * index); duration: 300 + index * 70; easing.type: Easing.InOutSine }
                            }
                        }
                    }
                }
            }
            Label { anchors.verticalCenter: parent.verticalCenter; font.pixelSize: Style.restText;
                text: [rest.player?.trackTitle, rest.player?.trackArtist].filter(s => s).join(" — ")
                width: Math.min(implicitWidth, Style.restMedia)
            }
        }

        Item { width: Style.space(4); height: 1 }
        Separator {}
        Item { width: Style.space(4); height: 1 }

        // The time. A press opens Today: the month, and what your apps said earlier.
        Segment {
            id: clockSeg
            hint: Qt.formatDateTime(clock.date, "dddd d MMMM yyyy")
            onHoveredChanged: rest.hover(clockSeg, hovered)
            onClicked: rest.todayRequested()
            SystemClock { id: clock; precision: SystemClock.Minutes }
            Label { anchors.verticalCenter: parent.verticalCenter; text: Qt.formatDateTime(clock.date, "ddd d MMM"); dim: Style.textDim; font.pixelSize: Style.restText }
            Label { id: time; anchors.verticalCenter: parent.verticalCenter; text: Style.formatTime(clock.date); font.weight: Font.DemiBold; font.pixelSize: Style.restTime }
        }

        Item { width: Style.space(4); height: 1 }
        Separator {}
        Item { width: Style.space(4); height: 1 }

        // Apps that keep running in the background: a press opens one, the right button its menu.
        Repeater {
            model: SystemTray.items
            delegate: Segment {
                id: tray
                required property var modelData
                pad: Style.space(7)
                hint: modelData.tooltipTitle || modelData.title || ""
                onHoveredChanged: rest.hover(tray, hovered)
                onClicked: {
                    if (!modelData.onlyMenu) { modelData.activate(); return; }
                    if (modelData.hasMenu) { const p = tray.mapToItem(null, 0, 0); modelData.display(QsWindow.window, p.x, p.y); }
                }
                onRightClicked: if (modelData.hasMenu) { const p = tray.mapToItem(null, 0, 0); modelData.display(QsWindow.window, p.x, p.y); }
                IconImage { anchors.verticalCenter: parent.verticalCenter; implicitSize: Style.restIcon; source: tray.modelData.icon }
            }
        }
        // The screen is shared (a call, a stream; niri says so): an amber screen mark and what is shared (amber:
        // it concerns you and waits on you to stop it; red is kept for what failed). A press opens
        // the Core on what it shows and stopping it (takumi screen share). Remote help has its own mark below.
        Segment {
            id: shareSeg
            visible: rest.niri.sharing && rest.poll.remote === 0
            pad: Style.space(9)
            hint: rest.niri.shareWords + " · press to choose what it shows, or stop"
            onHoveredChanged: rest.hover(shareSeg, hovered)
            onClicked: rest.searchRequested("screen sharing")
            Icon { anchors.verticalCenter: parent.verticalCenter; name: "display"; size: Style.restIcon; color: Theme.waiting }
            Label { anchors.verticalCenter: parent.verticalCenter; font.pixelSize: Style.restText; color: Theme.waiting; text: "Sharing" }
        }
        // A recording in progress: an amber mark that breathes and how long it has run. A press stops it.
        Segment {
            id: recSeg
            visible: rest.poll.recording
            pad: Style.space(10)
            hint: "Recording the screen · press to stop"
            onHoveredChanged: rest.hover(recSeg, hovered)
            onClicked: Quickshell.execDetached(["takumi", "screen", "record", "stop"])
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: Style.space(10); height: width; radius: width / 2
                color: Theme.waiting
                SequentialAnimation on opacity {
                    running: rest.speaking === "recording" && Style.continuousMotion; loops: Animation.Infinite
                    NumberAnimation { to: 0.35; duration: Style.breathe; easing.type: Easing.InOutSine }
                    NumberAnimation { to: 1; duration: Style.breathe; easing.type: Easing.InOutSine }
                }
            }
            Label {
                id: recTime
                anchors.verticalCenter: parent.verticalCenter
                font.pixelSize: Style.restText; color: Theme.waiting
                property real nowSecs: Date.now() / 1000
                readonly property int secs: Math.max(0, Math.floor(nowSecs - rest.poll.recordingSince))
                text: Math.floor(secs / 60) + ":" + String(secs % 60).padStart(2, "0")
                Timer { interval: 1000; repeat: true; triggeredOnStart: true; running: rest.poll.recording; onTriggered: recTime.nowSecs = Date.now() / 1000 }
            }
        }
        // Someone you let in sees this screen (takumi screen remote): a quiet mark while it waits, amber while
        // they are connected. A press opens the Core on stopping it.
        Segment {
            id: remoteSeg
            visible: rest.poll.remote > 0
            pad: Style.space(9)
            hint: rest.poll.remote > 1 ? "Someone is seeing and using this screen · press to stop" : "Remote help is on · press to stop"
            onHoveredChanged: rest.hover(remoteSeg, hovered)
            onClicked: rest.searchRequested("stop remote help")
            Icon { anchors.verticalCenter: parent.verticalCenter; name: "person"; size: Style.restIcon
                   color: rest.poll.remote > 1 ? Theme.waiting : Theme.withAlpha(Theme.foreground, Style.textDim) }
        }
        // Intent, or any command that talks, still working after the Core was closed: a ring that turns, whose
        // it is and what it is doing now. A press opens the Core on it.
        Segment {
            id: workSeg
            visible: rest.working !== ""
            hint: (rest.workingTitle ? rest.workingTitle + " · " : "") + rest.working + " · press to see"
            onHoveredChanged: rest.hover(workSeg, hovered)
            onClicked: rest.openRequested()
            Item {
                anchors.verticalCenter: parent.verticalCenter
                width: Style.restIcon; height: width
                Rectangle {
                    anchors.fill: parent; radius: width / 2
                    color: "transparent"; border.width: Style.space(1.5); border.color: Theme.accentTint(0.28)
                }
                // The lit part of the ring: a dot riding it (still, under reduced motion or without 3D).
                Item {
                    anchors.fill: parent
                    Rectangle { anchors.horizontalCenter: parent.horizontalCenter; y: -height / 2 + Style.space(0.75); width: Style.space(5); height: width; radius: width / 2; color: Theme.accent }
                    RotationAnimation on rotation { running: rest.speaking === "working" && Style.continuousMotion; from: 0; to: 360; duration: Style.sweep; loops: Animation.Infinite }
                }
            }
            Label { anchors.verticalCenter: parent.verticalCenter; visible: rest.workingTitle !== ""; text: rest.workingTitle; font.pixelSize: Style.restText; font.weight: Font.DemiBold; width: Math.min(implicitWidth, Style.space(140)) }
            Label { anchors.verticalCenter: parent.verticalCenter; text: rest.working; font.pixelSize: Style.restText; dim: Style.textDim; width: Math.min(implicitWidth, Style.restMedia) }
        }
        // Dictation is listening (takumi voice): live accent micro-waveform (static mic under reduced motion).
        Segment {
            id: dictSeg
            visible: rest.poll.dictating
            pad: Style.space(9)
            hint: "Listening · press, or Super+H, to stop and type it"
            onHoveredChanged: rest.hover(dictSeg, hovered)
            onClicked: Quickshell.execDetached(["takumi", "voice", "stop"])
            Icon {
                visible: !Style.continuousMotion
                anchors.verticalCenter: parent.verticalCenter; name: "mic"; size: Style.restIcon; color: Theme.accent
            }
            Row {
                visible: Style.continuousMotion
                anchors.verticalCenter: parent.verticalCenter
                height: Style.space(14)
                spacing: Style.space(2)
                Repeater {
                    model: [0.45, 0.95, 0.65, 0.85]
                    delegate: Rectangle {
                        required property real modelData
                        required property int index
                        anchors.verticalCenter: parent.verticalCenter
                        width: Style.space(2.5); radius: width / 2
                        height: parent.height * modelData
                        color: Theme.accent
                        SequentialAnimation on height {
                            running: rest.speaking === "dictating" && Style.continuousMotion
                            loops: Animation.Infinite
                            NumberAnimation { to: Style.space(14) * (0.25 + 0.15 * index); duration: 220 + index * 65; easing.type: Easing.InOutSine }
                            NumberAnimation { to: Style.space(14) * (1.0 - 0.1 * index); duration: 240 + index * 55; easing.type: Easing.InOutSine }
                        }
                    }
                }
            }
        }
        // A timer is running (takumi timer): what is left of the next one. A press opens Today, which lists them.
        Segment {
            id: timerSeg
            visible: timerLeft.secs > 0
            pad: Style.space(9)
            hint: "Timer · rings at " + Style.formatTime(new Date(rest.poll.timerAt * 1000)) + " · press for Today"
            onHoveredChanged: rest.hover(timerSeg, hovered)
            onClicked: rest.todayRequested()
            Icon { anchors.verticalCenter: parent.verticalCenter; name: "clock"; size: Style.restIcon; color: Theme.withAlpha(Theme.foreground, Style.textDim) }
            Label {
                id: timerLeft
                anchors.verticalCenter: parent.verticalCenter
                font.pixelSize: Style.restText; dim: Style.textDim
                property real nowSecs: Date.now() / 1000
                readonly property int secs: rest.poll.timerAt > 0 ? Math.max(0, Math.ceil(rest.poll.timerAt - nowSecs)) : 0
                text: secs >= 3600 ? Math.floor(secs / 3600) + ":" + String(Math.floor(secs % 3600 / 60)).padStart(2, "0") + " h"
                                   : Math.floor(secs / 60) + ":" + String(secs % 60).padStart(2, "0")
                Timer { interval: 1000; repeat: true; triggeredOnStart: true; running: rest.poll.timerAt > 0; onTriggered: timerLeft.nowSecs = Date.now() / 1000 }
            }
        }
        // Privacy: while an app records the microphone or takes the camera, its mark shows in the accent.
        // Dictation's own listening has its mark above.
        Segment {
            id: privacySeg
            visible: rest.poll.cameraInUse || (rest.poll.micInUse && !rest.poll.dictating)
            pad: Style.space(8)
            hint: rest.poll.cameraInUse && rest.poll.micInUse ? "Camera and microphone in use" : rest.poll.cameraInUse ? "Camera in use" : "Microphone in use"
            onHoveredChanged: rest.hover(privacySeg, hovered)
            onClicked: rest.searchRequested("microphone")
            Icon { visible: rest.poll.cameraInUse; anchors.verticalCenter: parent.verticalCenter; name: "video"; size: Style.restIcon; color: Theme.accent }
            Icon { visible: rest.poll.micInUse && !rest.poll.dictating; anchors.verticalCenter: parent.verticalCenter; name: "mic"; size: Style.restIcon; color: Theme.accent }
        }
        // A USB drive or card is open: a press offers to eject it.
        Segment {
            id: driveSeg
            visible: rest.poll.driveOpen !== ""
            pad: Style.space(9)
            hint: rest.poll.driveOpen + " is open · press to eject it"
            onHoveredChanged: rest.hover(driveSeg, hovered)
            onClicked: rest.searchRequested("eject")
            Icon { anchors.verticalCenter: parent.verticalCenter; name: "usb"; size: Style.restIcon; color: Theme.withAlpha(Theme.foreground, Style.textDim) }
        }
        // The keyboard layout, when there is more than one to type in: a press goes to the next.
        Segment {
            id: layoutSeg
            visible: rest.niri.layouts.length > 1
            pad: Style.space(9)
            hint: rest.niri.layout + " · press for the next layout"
            onHoveredChanged: rest.hover(layoutSeg, hovered)
            onClicked: rest.niri.nextLayout()
            Label { anchors.verticalCenter: parent.verticalCenter; text: rest.niri.layoutShort(rest.niri.layout); font.pixelSize: Style.restSmall; font.weight: Font.DemiBold; dim: Style.textDim }
        }
        // Looking around on the setup disc: a quiet way back to setup (Setup/InstallMark.qml, docs/iso.md).
        Setup.InstallMark { id: installMark; onHoveredChanged: rest.hover(installMark, hovered); onClicked: rest.searchRequested("Install Takumi") }
        // How the computer is: the network (in words when something is in the way, in the accent when a
        // sign-in page or a broken network stands in the way), the battery and the sound, together one door
        // to Quick settings. The wheel over them turns the sound up or down.
        Segment {
            id: status
            pad: Style.space(10)
            hint: rest.statusWords
            onHoveredChanged: rest.hover(status, hovered)
            onClicked: rest.quickRequested()
            onRightClicked: rest.quickRequested()
            readonly property color tone: rest.poll.attention ? Theme.accent : Theme.withAlpha(Theme.foreground, Style.textDim)
            // Updates are waiting, or one is ready: a small dot in the accent at the door's corner.
            Rectangle {
                parent: status
                visible: rest.poll.updates > 0 || rest.poll.updateReady
                width: Style.space(6); height: width; radius: width / 2
                color: Theme.accent
                x: status.width - width - Style.space(3); y: Style.space(5)
                z: 2
            }
            // The modes you turned on, each a quiet mark while it lasts.
            Icon { visible: rest.poll.dnd; anchors.verticalCenter: parent.verticalCenter; name: "bellOff"; size: Style.restIcon }
            Label {   // messages held back while do not disturb is on
                visible: rest.poll.dnd && !!rest.core && rest.core.noticesHeld > 0
                anchors.verticalCenter: parent.verticalCenter
                text: rest.core ? rest.core.noticesHeld : ""
                font.pixelSize: Style.restSmall; font.weight: Font.DemiBold; dim: Style.textDim
            }
            Icon {    // the microphone is muted: in the accent while an app is trying to listen
                visible: rest.poll.micMuted; anchors.verticalCenter: parent.verticalCenter; name: "micOff"; size: Style.restIcon
                color: rest.poll.micInUse ? Theme.accent : Theme.withAlpha(Theme.foreground, Style.textDim)
            }
            Icon {    // the internet goes through a VPN; it breathes while it connects
                id: vpnMark
                visible: rest.poll.vpn !== ""; anchors.verticalCenter: parent.verticalCenter; name: "shield"; size: Style.restIcon
                color: Theme.withAlpha(Theme.foreground, Style.textDim)
                SequentialAnimation on opacity {
                    running: rest.speaking === "vpn" && Style.continuousMotion; loops: Animation.Infinite
                    NumberAnimation { to: 0.35; duration: Style.breathe; easing.type: Easing.InOutSine }
                    NumberAnimation { to: 1; duration: Style.breathe; easing.type: Easing.InOutSine }
                    onStopped: vpnMark.opacity = 1
                }
            }
            Icon { visible: rest.poll.awake; anchors.verticalCenter: parent.verticalCenter; name: "cup"; size: Style.restIcon }
            Icon { visible: rest.poll.nightLight; anchors.verticalCenter: parent.verticalCenter; name: "moon"; size: Style.restIcon }
            WheelHandler {
                property real acc: 0
                onWheel: event => {
                    acc += event.angleDelta.y;
                    while (Math.abs(acc) >= 120) { Quickshell.execDetached(["takumi", "audio", "volume", ["down", "up"][acc > 0 ? 1 : 0]]); acc -= acc > 0 ? 120 : -120; }
                }
            }
            Item {
                anchors.verticalCenter: parent.verticalCenter
                width: Style.restIcon; height: Style.restIcon
                SignalIcon { visible: rest.poll.link === "wifi"; bars: rest.poll.bars; size: Style.restIcon; color: status.tone }
                Icon { visible: rest.poll.link !== "wifi"; name: rest.poll.link === "wired" ? "wired" : "wifiOff"; size: Style.restIcon; color: status.tone }
            }
            Label { anchors.verticalCenter: parent.verticalCenter; font.pixelSize: Style.restText; visible: text !== ""; text: rest.netWords; color: status.tone }
            // The battery: drawn, not a glyph; its fill the colour of the state.
            Item {
                visible: rest.poll.battery >= 0
                width: Style.space(23); height: Style.space(12)
                anchors.verticalCenter: parent.verticalCenter
                Rectangle { anchors.fill: parent; anchors.rightMargin: 2; radius: Style.space(3.5); color: "transparent"; border.width: 1; border.color: Theme.tint(Style.textDim) }
                Rectangle { x: parent.width - 2; y: parent.height / 2 - 2.5; width: 2; height: 5; radius: 1; color: Theme.tint(Style.textDim) }
                Rectangle {
                    x: 2; y: 2; height: parent.height - 4
                    width: Math.max(1, (parent.width - 6) * Math.min(1, rest.poll.battery / 100))
                    radius: 2
                    // Low and not charging waits on you (plug in): amber. Red is kept for what failed.
                    color: rest.poll.charging ? Theme.accent : rest.poll.battery <= 15 ? Theme.waiting : Theme.tint(0.7)
                    Behavior on width { NumberAnimation { duration: Style.enter } }
                }
            }
            // The number in tabular figures, the unit dimmer than it. Measured against the widest value so the
            // capsule never shifts as it changes.
            Row {
                visible: rest.poll.battery >= 0
                anchors.verticalCenter: parent.verticalCenter
                Label {
                    id: batteryText
                    anchors.verticalCenter: parent.verticalCenter; font.pixelSize: Style.restText
                    text: rest.poll.battery; dim: Style.textDim
                    horizontalAlignment: Text.AlignRight
                    TextMetrics { id: widest; font: batteryText.font; text: "100" }
                    width: widest.width
                }
                Label { anchors.verticalCenter: parent.verticalCenter; font.pixelSize: Style.restText; text: "%"; dim: Style.textFaint }
            }
            Icon {
                visible: rest.poll.volume >= 0
                anchors.verticalCenter: parent.verticalCenter
                name: rest.poll.muted || rest.poll.volume === 0 ? "mute" : "vol"; size: Style.restIcon
            }
        }
    }
}
