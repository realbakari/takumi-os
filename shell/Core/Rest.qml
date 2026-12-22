// The Core at rest: what you are in, where you are, what is playing, the time, and how the computer is.
// Each part shows only when it has something to say; nothing stands in for an empty place. Every part you
// can press is a segment that lights under the pointer and gives a little when pressed. See docs/shell.md.
import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import Quickshell.Services.Mpris
import Quickshell.Services.SystemTray
import "../Look"
import "../Look/Strip.js" as Strip
import "../Parts"
import "../Setup" as Setup
import "../Hands"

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
    signal mapRequested(int id)
    // What is left of a timer or a focus session, as the bar shows it: 4:05, or 1:20 h past an hour.
    function clockWords(secs) {
        return secs >= 3600 ? Math.floor(secs / 3600) + ":" + String(Math.floor(secs % 3600 / 60)).padStart(2, "0") + " h"
                            : Math.floor(secs / 60) + ":" + String(secs % 60).padStart(2, "0");
    }
    function showMap(id) {
        closeMenu();
        peekFrom = null;
        mapRequested(id);
    }
    signal openRequested()
    signal searchRequested(string text)
    signal quickRequested()
    signal todayRequested()

    implicitWidth: row.implicitWidth + Style.corePadLeft + Style.stepSnug
    implicitHeight: Style.coreHeight
    width: implicitWidth
    height: implicitHeight

    Process {
        id: browserMenu
        onExited: code => {
            if (code === 1 || code === 127) rest.searchRequested("menu");
        }
    }

    // Each screen shows its own: the window its workspace is on, that window's app, and its title without
    // the app's name repeated at the end ("… — Mozilla Firefox").
    readonly property var workspace: niri.activeWorkspace(output)
    readonly property var window: workspace && workspace.active_window_id != null
        ? niri.windows.find(w => w.id === workspace.active_window_id) ?? null : null
    readonly property var app: window ? entryOf(appOf(window.app_id, window.title)) : null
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
    Connections { target: Theme; function onIconRevisionChanged() { if (!ownIconList.running) ownIconList.running = true; } }
    // An app's icon, found as the Palette's app grid finds it: Takumi's own drawing, else the icon its .desktop
    // file names, else one named like the app; "" when the icon theme has none (a name it lacks draws a
    // checkerboard, so iconPath is asked to check).
    // Takumi's own apps (shell/apps) are Quickshell windows: niri knows them all as org.quickshell. Each is its
    // takumi-*.desktop entry whose Name is the window's title, so the capsule names it and draws its own face.
    function appOf(appId, title) {
        if (appId !== "org.quickshell" || !title) return appId ?? "";
        const name = title === "Drop-down" ? "Terminal" : title;   // the terminal's other window (takumi window drop)
        for (const e of DesktopEntries.applications.values) if (e.id.startsWith("takumi-") && e.name === name) return e.id;
        return appId;
    }
    function entryOf(appId) { return appId ? (DesktopEntries.byId(appId) ?? DesktopEntries.heuristicLookup(appId)) : null; }
    function iconFor(appId, entry) {
        const e = entry === undefined ? entryOf(appId) : entry;
        // The theme's revision rides along so a redrawn icon is read again, not taken from the picture cache.
        for (const n of [e?.icon ?? "", appId ?? ""]) if (n && ownIcons[n]) return "file://" + ownIconDir + "/" + n + ".svg";
        if (e?.icon) return Quickshell.iconPath(e.icon, true);
        return appId ? Quickshell.iconPath(appId, true) : "";
    }
    readonly property string appIconSource: iconFor(appOf(window?.app_id, window?.title), app)
    // Takumi's own word for an app it ships whose name means nothing to a newcomer.
    readonly property var ownNames: ({ "foot": "Terminal", "footclient": "Terminal" })
    function nameFor(appId, entry) {
        const e = entry === undefined ? entryOf(appId) : entry;
        if (ownNames[appId ?? ""]) return Words.tr(ownNames[appId]);
        return (String(e?.id ?? "").startsWith("takumi-") ? Words.tr(e.name) : e?.name) ?? plainId(appId);   // others name themselves
    }
    // An app with no .desktop file to name it: the last part of its id, capitalised ("org.mozilla.firefox" is
    // Firefox, its mark F), never the reverse-domain id itself.
    function plainId(appId) {
        const last = String(appId ?? "").split(".").filter(p => p !== "").pop() ?? "";
        const words = last.replace(/[-_]+/g, " ").trim();
        return words ? words.charAt(0).toUpperCase() + words.slice(1) : "";
    }
    readonly property string appName: nameFor(appOf(window?.app_id, window?.title), app)
    readonly property string title: {
        let t = (window?.title ?? "").trim();
        const cut = Math.max(t.lastIndexOf(" — "), t.lastIndexOf(" - "));
        if (cut > 0 && appName && t.slice(cut + 3).toLowerCase().includes(appName.toLowerCase())) t = t.slice(0, cut);
        return t.toLowerCase() === appName.toLowerCase() ? "" : t;
    }
    // The strip's marks (Look/Strip.js): one per column, left to right, then the windows floating over it;
    // as many as there is room for, the current one always among them.
    readonly property var marks: Strip.marks(niri.windows, workspace).map(m => Object.assign({}, m, { appId: appOf(m.appId, m.title) }))
    // Leave room for the status controls as the logical screen narrows.
    readonly property bool compact: screenWidth < Style.space(1040)
    readonly property var markSpan: Strip.span(marks, compact ? 3 : Style.restMarks)
    readonly property var shownMarks: marks.slice(markSpan.first, markSpan.last)

    // A mark's menu (Core/WindowMenu.qml draws it above the capsule, where the word under the pointer goes).
    // It holds the window it was opened on; it closes when that window does, when a choice is made, when the
    // mark is pressed again, and a moment after the pointer leaves it and its mark.
    property var menuMark: null
    property real menuX: 0                 // the middle of its mark, in the capsule's coordinates, when it opened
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
    function act(verb, mark, dest) {
        closeMenu();
        if (!mark) return;
        Quickshell.execDetached(["takumi", "window", "act", verb, String(mark.windowId)]);
    }
    // Workspaces worth showing: the one you are on, every one with a window, and every one you named (a named
    // workspace stays when it is empty: takumi window name).
    readonly property var spaces: niri.workspacesOn(output).filter(w => w.is_active || !!w.name
        || (w.active_window_id != null && niri.windows.some(x => x.workspace_id === w.id && !minimisedIds.includes(x.id))))
    // Windows put away with the yellow light on a floating window's handle (Core/Handle.qml): takumi window act
    // minimise parks each on the empty workspace at the end of its screen and writes "id home" in this file. The
    // workspace that holds only them is not shown as a slot; instead one mark says how many wait, names them
    // above the capsule, and a press brings the last one back where it was. A window you went to yourself, or one
    // that has closed, no longer counts.
    property var minimisedLines: []
    FileView {
        path: (Quickshell.env("XDG_RUNTIME_DIR") || (Quickshell.env("HOME") + "/.cache")) + "/takumi/minimised"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: rest.minimisedLines = text().split("\n").map(l => parseInt(l.split(" ")[0])).filter(n => !isNaN(n))
        onLoadFailed: rest.minimisedLines = []
    }
    readonly property var minimised: minimisedLines.map(id => niri.windows.find(x => x.id === id)).filter(x => x && !x.is_focused)
    readonly property var minimisedIds: minimised.map(x => x.id)
    readonly property var minimisedOnScreen: minimised.filter(x => niri.workspacesOn(output).some(w => w.id === x.workspace_id))
    // Coding agents Takumi opened, newest first (lib/agents.sh writes the file as each one's state changes).
    property var agents: []
    property int agentNow: 0
    FileView {
        path: (Quickshell.env("XDG_RUNTIME_DIR") || (Quickshell.env("HOME") + "/.cache")) + "/takumi/agents.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: { try { const a = JSON.parse(text()); rest.agents = Array.isArray(a) ? a : []; } catch (e) { rest.agents = []; } }
        onLoadFailed: rest.agents = []
    }
    function homeShort(d) { const h = Quickshell.env("HOME"); return h && d.startsWith(h) ? "~" + d.slice(h.length) : d; }
    function agentFor(s) {
        if (s < 60) return Words.tr("under a minute");
        if (s < 3600) return Math.floor(s / 60) + " min";
        return Math.floor(s / 3600) + " h " + Math.floor(s % 3600 / 60) + " min";
    }
    // What an agent may run without asking (lib/agents.sh, agents_sum): grants for the rest of its turn ("task"),
    // or until a time ("Until tonight"). The clock that counts them down ticks once a minute, only while one of
    // them has a time; a grant whose time has passed is gone from the ring before the file says so.
    property int grantNow: Math.floor(Date.now() / 1000)
    readonly property bool grantsTimed: agents.some(a => (a.grants || []).some(g => typeof g.until === "number"))
    Timer { interval: 60000; repeat: true; triggeredOnStart: true; running: rest.grantsTimed; onTriggered: rest.grantNow = Math.floor(Date.now() / 1000) }
    function liveGrants(a) { return (a.grants || []).filter(g => g.until === "task" || (typeof g.until === "number" && g.until > grantNow)); }
    // The share of a grant still to run, 0 to 1: the latest timed one, counted from when you said so (twelve
    // hours for a grant from before that was kept); a grant for the task has no clock and stays whole.
    function grantLeft(gs) {
        const timed = gs.filter(g => typeof g.until === "number");
        if (timed.length === 0) return 1;
        const g = timed.reduce((a, b) => b.until > a.until ? b : a);
        const span = g.from > 0 && g.from < g.until ? g.until - g.from : 43200;
        return Math.max(0, Math.min(1, (g.until - grantNow) / span));
    }
    function grantWords(gs) {
        if (gs.length === 0) return "";
        const names = Array.from(new Set(gs.map(g => g.command)));
        const what = names.length === 1 ? "takumi " + names[0] : Words.tr("{n} commands", { n: names.length });
        const timed = gs.filter(g => typeof g.until === "number");
        if (timed.length === 0) return Words.tr("may run {what} without asking for this task", { what: what });
        const end = timed.reduce((a, b) => b.until > a.until ? b : a).until;
        return Words.tr("may run {what} without asking until {time}, {left} left",
                        { what: what, time: Style.formatTime(new Date(end * 1000)), left: agentFor(end - grantNow).replace(/ 0 min$/, "") });
    }
    // Nothing open on this workspace: beside "Search", the apps you open most, so there is a place to start
    // without typing. Counted from the Palette's own record of what you opened (Core/Providers.qml), the
    // everyday apps first until you have one (as Open.qml's row of apps); read again whenever the workspace
    // empties. They give way to the window's name and the strip's marks as soon as a window opens.
    readonly property int faceRoom: compact ? 3 : 5
    readonly property string historyPath: Quickshell.env("HOME") + "/.local/state/takumi/palette/history"
    readonly property var everyday: ["firefox", "takumi-files", "takumi-terminal", "org.gnome.TextEditor", "libreoffice-writer", "io.github.celluloid_player.Celluloid"]
    property var opened: ({})
    Process {
        id: openedReader
        running: true
        command: ["sh", "-c", 'cat "$1" 2>/dev/null | sort | uniq -c', "_", rest.historyPath]
        stdout: StdioCollector {
            onStreamFinished: {
                const counts = {};
                for (const line of this.text.split("\n")) { const m = line.trim().match(/^(\d+) (.*)$/); if (m) counts[m[2]] = Number(m[1]); }
                rest.opened = counts;
            }
        }
    }
    onWindowChanged: if (window === null && !openedReader.running) openedReader.running = true
    // (Reading the list of apps makes it listen for apps installed or removed; byId alone does not.)
    readonly property var faces: window !== null || DesktopEntries.applications.values.length === 0 ? []
        : Strip.favourites(opened, everyday, id => DesktopEntries.byId(id) !== null, faceRoom)
    // Opening one counts, as it would from the Palette, so the row keeps following what you use.
    function launch(appId) {
        const e = DesktopEntries.byId(appId);
        if (!e) return;
        Quickshell.execDetached(["sh", "-c", 'mkdir -p "$(dirname "$1")" && printf "%s\\n" "$2" >> "$1"', "_", historyPath, "app:" + appId]);
        e.execute();
    }
    // The word above a workspace's slot (Look/Strip.js): its name or number, and how many windows it holds.
    function windowsOn(id) { return Strip.held(niri.windows, id); }
    function spaceWords(ws, held) { return Strip.spaceWords(ws, held); }
    // What is playing, or paused with a song still in it.
    readonly property var player: {
        const ps = Mpris.players.values;
        return ps.find(p => p.isPlaying) ?? ps.find(p => (p.trackTitle ?? "") !== "") ?? null;
    }
    // The network in words, only when something is in the way.
    readonly property string netWords: poll.link === "none" ? Words.tr("Offline")
        : poll.connectivity === "portal" ? Words.tr("Sign in")
        : (poll.connectivity === "limited" || poll.connectivity === "none") ? Words.tr("No internet") : ""
    // The same, all of it in words, for the word above the status marks.
    readonly property string statusWords: {
        const parts = [];
        if (poll.dnd) parts.push(Words.tr("Do not disturb") + (core && core.noticesHeld > 0 ? " · " + Words.tr("{n} held", { n: core.noticesHeld }) : ""));
        if (poll.micMuted) parts.push(Words.tr("Microphone off"));
        if (poll.awake) parts.push(Words.tr("Staying awake"));
        else if (poll.heldBy.length) parts.push(Words.tr("Kept awake by {app}", { app: poll.heldBy.length > 2 ? Words.tr("{app} and {n} more", { app: poll.heldBy[0], n: poll.heldBy.length - 1 }) : poll.heldBy.length === 2 ? Words.tr("{a} and {b}", { a: poll.heldBy[0], b: poll.heldBy[1] }) : poll.heldBy[0] }));
        if (poll.nightLight) parts.push(Words.tr("Night light"));
        if (poll.remote > 0) parts.push(poll.remote > 1 ? Words.tr("Someone is using this screen") : Words.tr("Remote help on"));
        else if (niri.sharing) parts.push(niri.shareWords);
        if (poll.link === "wifi") parts.push(Words.tr("Wi-Fi") + " " + (netWords ? "· " + netWords.toLowerCase() : [Words.tr("weak"), Words.tr("good"), Words.tr("strong")][Math.max(0, poll.bars - 1)]));
        else if (poll.link === "wired") parts.push(Words.tr("Wired") + (netWords ? " · " + netWords.toLowerCase() : ""));
        else parts.push(Words.tr("Offline"));
        if (poll.vpn) parts.push(poll.vpnConnecting ? Words.tr("Connecting VPN {name}", { name: poll.vpn }) : Words.tr("VPN {name}", { name: poll.vpn }));
        if (poll.battery >= 0) parts.push(poll.charging ? Words.tr("Charging {percent}%", { percent: poll.battery }) : Words.tr("Battery {percent}%", { percent: poll.battery }));
        if (poll.volume >= 0) parts.push(poll.muted ? Words.tr("Muted") : Words.tr("Sound {percent}%", { percent: poll.volume }));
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
    // What Hands is doing, in the Core's words (the mark at rest and the one kept while the Core is away).
    readonly property string handsWords: HandsState.handsWords
    // Mapped again whenever the row's layout moves (the 0 * terms only make the binding listen to them).
    readonly property real peekX: peekFrom ? peekFrom.mapToItem(rest, peekFrom.width / 2, 0).x + 0 * (row.width + peekFrom.x + peekFrom.width) : 0

    component Separator: Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: 1; height: Style.space(16); color: Theme.tint(Style.lineHair)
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
                property string hint: Words.tr("Search apps, settings and files")
                anchors.fill: parent; anchors.margins: -Style.space(4)
                hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                onClicked: rest.openRequested()
                onContainsMouseChanged: rest.hover(emblemArea, containsMouse)
            }
        }

        Item { width: Style.space(4); height: 1 }

        // What you are in: the app and its window's title. A press opens the Core on that app: its windows,
        // and everything else about it. The right button opens that window's menu, as on its mark, so the window
        // you are in can be closed, floated or moved with the pointer even when it is the only one.
        Segment {
            id: appSeg
            readonly property var mark: rest.window ? (rest.marks.find(m => m.windowId === rest.window.id) ?? null) : null
            readonly property bool menuOn: rest.menuMark !== null && mark !== null && rest.menuMark.windowId === mark.windowId
            visible: rest.window !== null
            hint: Words.tr("Search {app} · right-click for this window", { app: rest.appName })
            onHoveredChanged: { if (menuOn) rest.menuHover(hovered); else rest.hover(appSeg, hovered); }
            onClicked: { rest.closeMenu(); rest.searchRequested(rest.appName); }
            onRightClicked: if (mark) rest.openMenu(mark, appSeg)
            AppIcon {
                anchors.verticalCenter: parent.verticalCenter
                size: Style.restAppIcon
                source: rest.appIconSource
                name: rest.appName
                visible: rest.appIconSource !== ""
            }
            Label { anchors.verticalCenter: parent.verticalCenter; font.pixelSize: Style.restText; text: rest.appName; font.weight: Font.DemiBold }
            Label { anchors.verticalCenter: parent.verticalCenter; font.pixelSize: Style.restText;
                visible: text !== "" && !rest.compact
                text: rest.title
                dim: Style.textDim
                width: Math.min(implicitWidth, Math.min(Style.restTitle, rest.screenWidth * 0.2))
            }
        }
        // Browser menus often stay inside their windows instead of being
        // exported to the Palette. Keep a direct route alongside the title.
        Segment {
            id: browserActions
            readonly property string appId: String(rest.window?.app_id ?? "").toLowerCase()
            visible: !!rest.window && rest.niri.focusedWindowId === rest.window.id
                && ["firefox", "firefox-esr", "org.mozilla.firefox", "google-chrome", "google-chrome-stable",
                    "com.google.chrome", "chromium", "chromium-browser", "org.chromium.chromium"].includes(appId)
            pad: Style.stepSnug
            hint: Words.tr("Open {app} menu", { app: rest.appName })
            onHoveredChanged: rest.hover(browserActions, hovered)
            onClicked: {
                if (!rest.window || browserMenu.running) return;
                rest.closeMenu();
                browserMenu.command = ["takumi", "app", "header", String(rest.window.id)];
                browserMenu.running = true;
            }
            Icon {
                anchors.verticalCenter: parent.verticalCenter
                name: "menu"; size: Style.icon
                color: Theme.foreground
            }
        }
        // Window actions remain reachable by pointer even with one stacked column.
        Segment {
            id: windowActions
            visible: !!appSeg.mark
            pad: Style.stepSnug
            selected: appSeg.menuOn
            hint: Words.tr("{app} window", { app: rest.appName })
            onHoveredChanged: { if (appSeg.menuOn) rest.menuHover(hovered); else rest.hover(windowActions, hovered); }
            onClicked: if (appSeg.mark) rest.openMenu(appSeg.mark, windowActions)
            Icon {
                anchors.verticalCenter: parent.verticalCenter
                name: "chevron"
                size: Style.iconSmall
                color: appSeg.menuOn ? Theme.accent : Theme.tint(Style.textDim)
                rotation: Style.coreTop !== appSeg.menuOn ? 90 : -90
                Behavior on rotation { NumberAnimation { duration: Style.quick; easing.type: Easing.OutCubic } }
            }
        }
        // The strip, when it holds more than one window: a mark per column, the app's own icon, small, then the
        // windows floating over it after a hairline. A short line marks focus. A press goes to the window, the middle button closes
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
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                property real acc: 0
                onWheel: event => {
                    acc += event.angleDelta.y;
                    if (Math.abs(acc) >= 120) { rest.niri.action([acc > 0 ? "focus-column-left" : "focus-column-right"]); acc = 0; }
                }
            }
            StripMore { owner: rest; count: rest.markSpan.before; target: rest.marks[rest.markSpan.first - 1] ?? null }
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
                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: Style.coreTop ? -Style.stepHair : parent.height
                            width: Style.stepBlock; height: Style.stepHair; radius: height / 2
                            visible: markCell.mk.focused
                            color: Theme.accent
                        }
                        // The app's icon on its plate (Parts/AppIcon.qml), or the plate with a window drawn on it.
                        AppIcon {
                            anchors.centerIn: parent
                            size: Style.restMarkFace
                            source: mark.source
                            name: mark.name
                            // The windows you are not in step back a little; the one you are in is whole.
                            opacity: markCell.mk.focused || markArea.containsMouse ? 1 : Style.markRest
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
            StripMore { owner: rest; count: rest.markSpan.after; target: rest.marks[rest.markSpan.last] ?? null }
        }
        // Nothing open: the way in, in words.
        Segment {
            id: searchSeg
            raised: true; rim: false   // its fill alone: one mark per control
            pad: Style.stepBlock
            visible: rest.window === null
            hint: Words.tr("Search apps, settings and files")
            onHoveredChanged: rest.hover(searchSeg, hovered)
            onClicked: rest.openRequested()
            Icon { anchors.verticalCenter: parent.verticalCenter; name: "search"; size: Style.restIcon }
            Label { anchors.verticalCenter: parent.verticalCenter; font.pixelSize: Style.restText; text: Words.tr("Search") }
        }
        // Nothing open: the apps you open most, a mark each, in the strip's order of use. A press opens one.
        Row {
            visible: rest.faces.length > 0
            anchors.verticalCenter: parent.verticalCenter
            spacing: Style.stepTight
            Repeater {
                model: rest.faces
                delegate: RestApp { owner: rest }
            }
        }

        Segment {
            id: atlas
            raised: true; rim: false   // its fill alone: one mark per control
            pad: rest.compact ? Style.stepGroup : Style.stepBlock
            selected: rest.niri.overviewOpen
            hint: Words.tr("Workspaces") + " · " + Words.tr("Overview") + "  Super+O"
            onHoveredChanged: rest.hover(atlas, hovered)
            onClicked: {
                if (rest.niri.overviewOpen) rest.niri.action(["toggle-overview"]);
                else rest.showMap(-1);
            }
            onRightClicked: rest.niri.action(["toggle-overview"])
            Icon { anchors.verticalCenter: parent.verticalCenter; name: "strip"; size: Style.restIcon; color: Theme.foreground }
            Label {
                visible: !rest.compact && rest.spaces.length <= 1
                anchors.verticalCenter: parent.verticalCenter
                text: Words.tr("Workspaces")
                font.pixelSize: Style.caption
            }
        }

        // Workspaces by number, or by the name you gave one, when there is more than one to go to. The wheel over
        // them goes up and down.
        Row {
            visible: rest.spaces.length > 1 && rest.spaces.length <= (rest.compact ? 2 : 4)
            anchors.verticalCenter: parent.verticalCenter
            leftPadding: Style.space(4)
            spacing: Style.space(4)
            WheelHandler {
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                property real acc: 0
                onWheel: event => {
                    acc += event.angleDelta.y;
                    if (Math.abs(acc) >= 120) { rest.niri.action([acc > 0 ? "focus-workspace-up" : "focus-workspace-down"]); acc = 0; }
                }
            }
            Repeater {
                model: rest.spaces
                delegate: Rectangle {
                    id: slot
                    required property var modelData
                    // Its word above the capsule: which workspace, and what is on it.
                    readonly property int held: rest.windowsOn(modelData.id)
                    readonly property string hint: rest.spaceWords(modelData, held)
                    Accessible.role: Accessible.Button
                    Accessible.name: hint + (modelData.is_active ? ", current" : "")
                    Accessible.onPressAction: rest.niri.focusWorkspace(modelData.idx)
                    anchors.verticalCenter: parent.verticalCenter
                    // A number is a round slot; a name is a capsule as wide as its word.
                    width: Math.min(Style.space(86), Math.max(Style.restSlot, slotWord.implicitWidth + (modelData.name ? Style.space(14) : 0))); height: Style.restSlot; radius: height / 2
                    // Super+number moves here many times an hour, so the accent jumps to the workspace you are on;
                    // only the press gives.
                    color: modelData.is_active ? Theme.accent : Theme.tint(slotArea.containsMouse ? Style.fillHover * 3 : 0.07)
                    scale: slotArea.pressed ? Style.press : 1
                    Behavior on scale { NumberAnimation { duration: Style.quick; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.easeOut } }
                    Label {
                        id: slotWord
                        width: Math.min(implicitWidth, parent.width - Style.stepItem)
                        anchors.centerIn: parent
                        text: modelData.name || String(modelData.idx)
                        font.pixelSize: Style.restSmall; font.weight: Font.DemiBold
                        color: modelData.is_active ? Theme.accentInk : Theme.withAlpha(Theme.foreground, Style.textDim)
                    }
                    MouseArea {
                        id: slotArea
                        anchors.fill: parent; anchors.margins: -Style.space(2)
                        hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onContainsMouseChanged: rest.hover(slot, containsMouse)
                        onClicked: rest.niri.focusWorkspace(slot.modelData.idx)
                    }
                }
            }
        }

        // The windows you minimised on this screen: the minimise mark and how many, in the grey of the rest. Its
        // word names them; a press brings back the last one put away on this screen.
        Segment {
            id: heldSeg
            visible: rest.minimisedOnScreen.length > 0
            pad: Style.space(8)
            hint: Words.tr("Minimised") + ": " + rest.minimisedOnScreen.map(x => rest.nameFor(rest.appOf(x.app_id, x.title))).join(", ") + " · " + Words.tr("press to bring back the last")
            onHoveredChanged: rest.hover(heldSeg, hovered)
            // The last one put away on this screen, by its id: the file may hold windows of another screen.
            onClicked: Quickshell.execDetached(["takumi", "window", "act", "restore", String(rest.minimisedOnScreen[rest.minimisedOnScreen.length - 1].id)])
            Icon { anchors.verticalCenter: parent.verticalCenter; name: "minus"; size: Style.restIcon; color: Theme.withAlpha(Theme.foreground, Style.textDim) }
            Label {
                anchors.verticalCenter: parent.verticalCenter
                text: String(rest.minimisedOnScreen.length)
                font.family: Style.monoFamily; font.pixelSize: Style.restSmall
                color: Theme.withAlpha(Theme.foreground, Style.textDim)
            }
        }

        // Coding agents Takumi opened (takumi agent run): one ring each. A working agent is a quiet grey ring, one
        // that finished its turn a faint one, and one that asked you something a ring in the colour of what waits
        // on you, filled. One you let run a command without asking holds your word: a wedge of full ink inside a
        // faint ring, whole for the rest of its turn, and for a grant with an end only the time left, from the top
        // and clockwise, so it drains like a timer as the evening goes. Its word says who, what, where, for how long and what it may run;
        // a press goes to its window.
        Repeater {
            model: rest.agents
            delegate: Segment {
                id: agentSeg
                required property var modelData
                readonly property bool waits: modelData.state === "waiting"
                readonly property var grants: rest.liveGrants(modelData)
                readonly property bool granted: grants.length > 0
                readonly property real share: rest.grantLeft(grants)
                pad: Style.space(6)
                hint: (modelData.name || modelData.agent) + " · "
                    + (waits ? Words.tr("waits for you") : modelData.state === "idle" ? Words.tr("finished") : Words.tr("working"))
                    + (modelData.dir ? " · " + rest.homeShort(modelData.dir) : "")
                    + " · " + rest.agentFor(rest.agentNow - (modelData.changed || modelData.since || rest.agentNow))
                    + (granted ? " · " + rest.grantWords(grants) : "")
                    + (modelData.window ? " · " + Words.tr("press to go to it") : "")
                onHoveredChanged: { if (hovered) { rest.agentNow = Math.floor(Date.now() / 1000); rest.grantNow = rest.agentNow; } rest.hover(agentSeg, hovered); }
                onClicked: if (modelData.window) Quickshell.execDetached(["niri", "msg", "action", "focus-window", "--id", String(modelData.window)])
                Item {
                    id: ring
                    anchors.verticalCenter: parent.verticalCenter
                    width: Style.space(10); height: width
                    readonly property real stroke: Style.space(1.5)
                    // The wedge sits inside the ring with a hair of room, so the ring still reads as the agent's.
                    readonly property real r: width / 2 - stroke - Style.space(1)
                    Rectangle {
                        anchors.fill: parent; radius: width / 2
                        color: agentSeg.waits ? Theme.waiting : "transparent"
                        border.width: agentSeg.waits ? 0 : ring.stroke
                        border.color: Theme.withAlpha(Theme.foreground, agentSeg.modelData.state === "idle" ? Style.textFaint : Style.textDim)
                    }
                    Shape {
                        visible: agentSeg.granted && !agentSeg.waits && agentSeg.share > 0
                        anchors.fill: parent
                        preferredRendererType: Shape.CurveRenderer
                        ShapePath {
                            strokeColor: "transparent"
                            fillColor: Theme.foreground
                            startX: ring.width / 2; startY: ring.height / 2
                            PathAngleArc { moveToStart: false; centerX: ring.width / 2; centerY: ring.height / 2; radiusX: ring.r; radiusY: ring.r; startAngle: -90; sweepAngle: 360 * Math.min(agentSeg.share, 0.9999) }
                            PathLine { x: ring.width / 2; y: ring.height / 2 }
                        }
                    }
                }
            }
        }

        // What is playing: three bars in a quiet ink that move while it plays and nothing more important is moving
        // (still when drawing in software), the play mark while it is paused. A press plays or pauses it.
        Segment {
            id: mediaSeg
            visible: rest.player !== null
            hint: (rest.player?.identity || Words.tr("Music")) + " · " + (rest.player?.isPlaying ? Words.tr("press to pause") : Words.tr("press to play"))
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
            hint: Words.date(clock.date, "dddd d MMMM yyyy")
            onHoveredChanged: rest.hover(clockSeg, hovered)
            onClicked: rest.todayRequested()
            SystemClock { id: clock; precision: SystemClock.Minutes }
            Label { visible: !rest.compact; anchors.verticalCenter: parent.verticalCenter; text: Words.date(clock.date, "ddd d MMM"); dim: Style.textDim; font.pixelSize: Style.restText }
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
            Label { anchors.verticalCenter: parent.verticalCenter; font.pixelSize: Style.restText; color: Theme.waiting; text: Words.tr("Sharing") }
        }
        // A recording in progress: an amber mark that breathes and how long it has run. A press stops it.
        Segment {
            id: recSeg
            visible: rest.poll.recording
            pad: Style.space(10)
            hint: rest.poll.recorderCamera === "film" ? Words.tr("Recording the camera · press to stop")
                : rest.poll.recorderCamera === "yes" ? Words.tr("Recording the screen and camera · press to stop")
                : Words.tr("Recording the screen · press to stop")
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
            hint: rest.poll.remote > 1 ? Words.tr("Someone is seeing and using this screen · press to stop") : Words.tr("Remote help is on · press to stop")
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
            hint: Words.tr("Listening · press, or Super+H, to stop and type it")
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
        // A focus session (docs/focus.md): the leaf and what is left, a press opens Focus. Paused, the word for it
        // and what is left, fainter. Ended, it waits on you to say what you got done: amber, the one waiting signal.
        Segment {
            id: focusSeg
            readonly property string st: rest.poll.focusState
            readonly property bool waits: st === "ended"
            visible: st === "running" ? focusLeft.secs > 0 : st === "paused" || waits
            pad: Style.space(9)
            hint: (rest.poll.focusFor ? rest.poll.focusFor + " · " : "")
                  + (waits ? Words.tr("Focus ended · what did you get done? · press to say")
                   : st === "paused" ? Words.tr("Focus paused · press for Focus")
                   : Words.tr("Focus until {time} · press for Focus", { time: Style.formatTime(new Date(rest.poll.focusEnds * 1000)) }))
            onHoveredChanged: rest.hover(focusSeg, hovered)
            onClicked: Quickshell.execDetached(["takumi", "focus", "open"])
            Icon { anchors.verticalCenter: parent.verticalCenter; name: "leaf"; size: Style.restIcon; color: focusSeg.waits ? Theme.waitingText : Theme.withAlpha(Theme.foreground, Style.textDim) }
            Label {
                id: focusLeft
                anchors.verticalCenter: parent.verticalCenter
                font.pixelSize: Style.restText; font.features: { "tnum": 1 }
                color: focusSeg.waits ? Theme.waitingText : Theme.withAlpha(Theme.foreground, focusSeg.st === "paused" ? Style.textFaint : Style.textDim)
                property real nowSecs: Date.now() / 1000
                readonly property int secs: focusSeg.st === "paused" ? rest.poll.focusLeft
                    : rest.poll.focusEnds > 0 ? Math.max(0, Math.ceil(rest.poll.focusEnds - nowSecs)) : 0
                text: focusSeg.waits ? Words.tr("Done") : rest.clockWords(secs)
                Timer { interval: 1000; repeat: true; triggeredOnStart: true; running: focusSeg.st === "running"; onTriggered: focusLeft.nowSecs = Date.now() / 1000 }
            }
        }
        // A timer is running (takumi timer): what is left of the next one. A press opens Today, which lists them.
        // The next one is the focus session's own: the leaf above says it, so this stays out of the way.
        Segment {
            id: timerSeg
            visible: timerLeft.secs > 0 && !(focusSeg.st === "running" && Math.abs(rest.poll.timerAt - rest.poll.focusEnds) < 2)
            pad: Style.space(9)
            hint: Words.tr("Timer · rings at {time} · press for Today", { time: Style.formatTime(new Date(rest.poll.timerAt * 1000)) })
            onHoveredChanged: rest.hover(timerSeg, hovered)
            onClicked: rest.todayRequested()
            Icon { anchors.verticalCenter: parent.verticalCenter; name: "clock"; size: Style.restIcon; color: Theme.withAlpha(Theme.foreground, Style.textDim) }
            Label {
                id: timerLeft
                anchors.verticalCenter: parent.verticalCenter
                font.pixelSize: Style.restText; dim: Style.textDim
                property real nowSecs: Date.now() / 1000
                readonly property int secs: rest.poll.timerAt > 0 ? Math.max(0, Math.ceil(rest.poll.timerAt - nowSecs)) : 0
                text: rest.clockWords(secs)
                Timer { interval: 1000; repeat: true; triggeredOnStart: true; running: rest.poll.timerAt > 0; onTriggered: timerLeft.nowSecs = Date.now() / 1000 }
            }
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
        // Updates, a door of their own, never a dot to find. Waiting: the arrow and how many, in the quiet ink of
        // the other marks. Ready (a new system prepared): the one thing to do, in the accent, with the word for
        // it. Either way a press opens Updates (takumi update open): what changes, the update being made, and
        // Restart now once it is ready.
        Segment {
            id: updateSeg
            readonly property bool ready: rest.poll.updateReady
            visible: ready || rest.poll.updates > 0
            pad: Style.space(9)
            hint: ready ? Words.tr("Update ready, restart to use it")
                        : Words.n(rest.poll.updates, "{n} update waits", "{n} updates wait") + " · " + Words.tr("press to see what changes")
            onHoveredChanged: rest.hover(updateSeg, hovered)
            onClicked: Quickshell.execDetached(["takumi", "update", "open"])
            Icon {
                anchors.verticalCenter: parent.verticalCenter
                name: updateSeg.ready ? "restart" : "down"; size: Style.restIcon
                color: updateSeg.ready ? Theme.accentText : Theme.withAlpha(Theme.foreground, Style.textDim)
            }
            Label {
                anchors.verticalCenter: parent.verticalCenter
                text: updateSeg.ready ? Words.tr("Restart to update") : String(rest.poll.updates)
                color: updateSeg.ready ? Theme.accentText : Theme.withAlpha(Theme.foreground, Style.textDim)
                font.pixelSize: Style.restSmall; font.weight: Font.DemiBold
                font.features: { "tnum": 1 }
            }
        }
        // Looking around on the setup disc: a quiet way back to setup (Setup/InstallMark.qml, docs/iso.md).
        Setup.InstallMark { id: installMark; onHoveredChanged: rest.hover(installMark, hovered); onClicked: rest.searchRequested("Install Takumi") }
        // How the computer is: the network (in words when something is in the way, amber when a sign-in page
        // waits on you), the battery and the sound, together one door to Quick settings. The wheel over them
        // turns the sound up or down.
        Segment {
            id: status
            raised: true; rim: false   // its fill alone: one mark per control
            pad: Style.space(10)
            hint: rest.statusWords
            onHoveredChanged: rest.hover(status, hovered)
            onClicked: rest.quickRequested()
            onRightClicked: rest.quickRequested()
            // A sign-in page waits on you: amber. A network with no way out is said in words at full ink; the
            // accent stays for what is selected, red for what failed.
            readonly property color tone: rest.poll.connectivity === "portal" && rest.poll.link !== "none" ? Theme.waiting
                : rest.poll.attention ? Theme.foreground : Theme.withAlpha(Theme.foreground, Style.textDim)
            // The modes you turned on, each a quiet mark while it lasts.
            Icon { visible: rest.poll.dnd; anchors.verticalCenter: parent.verticalCenter; name: "bellOff"; size: Style.restIcon }
            Label {   // messages held back while do not disturb is on
                visible: rest.poll.dnd && !!rest.core && rest.core.noticesHeld > 0
                anchors.verticalCenter: parent.verticalCenter
                text: rest.core ? rest.core.noticesHeld : ""
                font.pixelSize: Style.restSmall; font.weight: Font.DemiBold; dim: Style.textDim
            }
            Icon {    // the microphone is muted: amber while an app is trying to listen, since unmuting waits on you
                visible: rest.poll.micMuted; anchors.verticalCenter: parent.verticalCenter; name: "micOff"; size: Style.restIcon
                color: rest.poll.micInUse ? Theme.waiting : Theme.withAlpha(Theme.foreground, Style.textDim)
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
            // Kept awake: by you (takumi power awake), or by an app that asked (a video, a presentation).
            Icon { visible: rest.poll.awake || rest.poll.heldBy.length > 0; anchors.verticalCenter: parent.verticalCenter; name: "cup"; size: Style.restIcon }
            Icon { visible: rest.poll.nightLight; anchors.verticalCenter: parent.verticalCenter; name: "moon"; size: Style.restIcon }
            WheelHandler {
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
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
                    // Low and not charging waits on you (plug in): amber. Charging is said by the bolt beside it,
                    // not by a colour: the accent stays for what is selected, red for what failed.
                    color: !rest.poll.charging && rest.poll.battery <= 15 ? Theme.waiting : Theme.tint(0.7)
                    Behavior on width { NumberAnimation { duration: Style.duration(Style.enter) } }
                }
            }
            // Plugged in: a bolt, steady from the moment it is plugged in until it is unplugged.
            Icon {
                visible: rest.poll.battery >= 0 && rest.poll.charging
                anchors.verticalCenter: parent.verticalCenter
                name: "bolt"; size: Style.restSmall
                color: Theme.withAlpha(Theme.foreground, Style.textDim)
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
        // Hands (docs/hands.md): while it works the computer with you, it says so just inside the privacy mark and
        // like it, in full ink and still, with words: listening, the step it is on, or paused while you have the
        // computer. The privacy mark stays the last word at rest (a settled decision). A press opens the Palette
        // on its rows; the stop mark beside it stops it at once, and is a Tab stop wherever the Core has the keyboard.
        Segment {
            id: handsSeg
            visible: HandsState.shown
            pad: Style.space(8)
            hint: HandsState.fastest ? Words.tr("Hands is working the computer with you, at its fastest pace · press for its rows")
                                     : Words.tr("Hands is working the computer with you · press for its rows")
            onHoveredChanged: rest.hover(handsSeg, hovered)
            onClicked: rest.searchRequested("hands")
            Icon { anchors.verticalCenter: parent.verticalCenter; name: "pointer"; size: Style.restIcon; color: Theme.foreground }
            // At its fastest pace (takumi hands pace fastest): a small bolt, dim, beside the words.
            Icon { visible: HandsState.fastest; anchors.verticalCenter: parent.verticalCenter; name: "bolt"; size: Style.restSmall
                   color: Theme.withAlpha(Theme.foreground, Style.textDim) }
            Label {
                anchors.verticalCenter: parent.verticalCenter
                width: Math.min(implicitWidth, Style.space(rest.compact ? 180 : 300))   // a long step is cut, never the Core
                text: rest.handsWords
                font.pixelSize: Style.restSmall; font.weight: Font.Medium
            }
        }
        Segment {
            id: handsStop
            visible: HandsState.shown
            keyboard: true
            pad: Style.space(6)
            hint: Words.tr("Stop Hands")
            onHoveredChanged: rest.hover(handsStop, hovered)
            onClicked: HandsState.stop()
            Icon { anchors.verticalCenter: parent.verticalCenter; name: "stop"; size: Style.restIcon; color: Theme.foreground }
        }
        // Privacy: while an app records the microphone, takes the camera or captures the screen, its mark shows
        // in full ink, still, with words: who, what, for how long ("Studio · microphone · 4:12"). Ink, not the
        // accent (that is for what is chosen) and not amber (nothing waits on you). Dictation's own listening
        // has its mark above. It sits in the outermost slot, after the status door, so it is the last word at rest.
        Segment {
            id: privacySeg
            readonly property bool microphone: rest.poll.micInUse && !rest.poll.dictating
            readonly property bool screen: rest.poll.screenInUse && !rest.niri.sharing && rest.poll.remote === 0
            readonly property bool video: rest.poll.cameraInUse || rest.poll.videoUnclassified
            visible: microphone || screen || video
            pad: Style.space(8)
            hint: {
                const marks = [];
                if (rest.poll.cameraInUse && microphone) marks.push(Words.tr("Camera and microphone in use"));
                else if (rest.poll.cameraInUse) marks.push(Words.tr("Camera in use"));
                else if (microphone) marks.push(Words.tr("Microphone in use"));
                if (screen) marks.push(Words.tr("Screen capture in progress"));
                if (rest.poll.videoUnclassified) marks.push(Words.tr("Video capture · source unknown"));
                return marks.join(" · ");
            }
            onHoveredChanged: rest.hover(privacySeg, hovered)
            onClicked: rest.searchRequested(microphone ? "microphone" : screen ? "screen sharing" : "camera")
            // Since when: set as the mark appears, so the time counts what this capture has run.
            property real since: 0
            property real now: 0
            onVisibleChanged: since = visible ? Date.now() : 0
            Component.onCompleted: if (visible) since = Date.now()
            Timer { interval: 1000; repeat: true; triggeredOnStart: true; running: privacySeg.visible; onTriggered: privacySeg.now = Date.now() }
            readonly property string what: video && microphone ? Words.tr("camera and microphone")
                : video ? Words.tr("camera") : microphone ? Words.tr("microphone") : Words.tr("screen")
            readonly property string ran: {
                const s = since > 0 ? Math.max(0, Math.floor((now - since) / 1000)) : 0;
                return s >= 3600 ? Math.floor(s / 3600) + ":" + String(Math.floor(s % 3600 / 60)).padStart(2, "0") + ":" + String(s % 60).padStart(2, "0")
                                 : Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0");
            }
            Icon { visible: privacySeg.screen; anchors.verticalCenter: parent.verticalCenter; name: "display"; size: Style.restIcon; color: Theme.foreground }
            Icon { visible: privacySeg.video; anchors.verticalCenter: parent.verticalCenter; name: "video"; size: Style.restIcon; color: Theme.foreground }
            Icon { visible: privacySeg.microphone; anchors.verticalCenter: parent.verticalCenter; name: "mic"; size: Style.restIcon; color: Theme.foreground }
            Label {
                anchors.verticalCenter: parent.verticalCenter
                text: [rest.poll.captureApp, privacySeg.what, privacySeg.ran].filter(w => w !== "").join(" · ")
                font.pixelSize: Style.restSmall; font.weight: Font.Medium
            }
        }
    }
}
