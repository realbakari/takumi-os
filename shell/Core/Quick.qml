// Quick settings: the Core grown into the switches people reach for most, as two rows of discs (the
// network, Bluetooth, do not disturb, the night light, staying awake, the microphone, the power mode, the
// look), two levels (the sound, and the screen's brightness where it has a backlight) and, while a song
// plays, what is playing (NowPlaying). A press on a disc switches it; a press on its words opens the
// Palette on that topic for the rest (networks, devices, schedules). The power button turns the switches
// into the four ways to stop. Typing anything opens the Palette with what you typed. State comes from
// `takumi switch state`; a press shows its result at once and the next read confirms it. See docs/shell.md.
import QtQuick
import Quickshell
import Quickshell.Io
import "../Look"
import "../Parts"
import "SoundName.js" as SoundName

FocusScope {
    id: quick
    required property var core
    required property var poll
    property var niri: null
    property bool active: false
    implicitWidth: Style.deckWidth
    implicitHeight: column.implicitHeight + 2 * Style.stepBlock

    property var st: ({})
    property real changedAt: 0             // a read that started before the last press is out of date
    property real readAt: 0
    property bool stopping: false          // the four ways to stop, in place of the tiles
    property string armed: ""              // a way to stop waiting for its second press
    property bool history: false           // what used the battery, in place of the tiles
    // Alt held over the ways to stop: Restart becomes a restart into the firmware's settings (UEFI setup),
    // when this computer can (takumi power restart --can-firmware, asked as they open).
    property bool altHeld: false
    property bool firmwareOffered: false
    Process { id: canFirmware; command: ["takumi", "power", "restart", "--can-firmware"]; onExited: code => quick.firmwareOffered = code === 0 }
    onAltHeldChanged: armed = ""
    onStoppingChanged: { armed = ""; altHeld = false; if (stopping && !canFirmware.running) canFirmware.running = true; }
    Keys.onReleased: event => { if (event.key === Qt.Key_Alt) altHeld = false; }
    readonly property bool aside: stopping || history

    PanelRefresh { active: quick.active; onRequested: quick.read() }
    onActiveChanged: {
        stopping = false; armed = ""; history = false;
        if (active) {
            // The switches are there at once: Quick settings opens many times a day, and a rise each time reads as lag.
            Qt.callLater(() => { if (quick.active) quick.forceActiveFocus(); });
        }
    }
    Timer { interval: 3000; repeat: true; running: quick.active; onTriggered: if (Date.now() - quick.changedAt > 1500) quick.read() }
    Timer { id: settle; interval: 1200; onTriggered: quick.read() }

    function read() { if (!reader.running) { readAt = Date.now(); reader.running = true; } }
    Process {
        id: reader
        command: ["takumi", "switch", "state"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (quick.readAt < quick.changedAt) return;
                try { quick.st = JSON.parse(this.text); } catch (e) {}
            }
        }
    }
    // Show the change at once, run the command, read the real state a moment later.
    function change(patch, argv) {
        st = Object.assign({}, st, patch);
        changedAt = Date.now();
        Quickshell.execDetached(argv);
        settle.restart();
    }

    readonly property var profileNames: ({ "power-saver": Words.tr("Power saver"), "balanced": Words.tr("Balanced"), "performance": Words.tr("Performance") })
    function nextProfile() {
        const order = ["balanced", "power-saver", "performance"].filter(p => (st.profiles ?? []).includes(p));
        if (!order.length) return "";
        return order[(order.indexOf(st.profile) + 1) % order.length];
    }
    function inHour() { const d = new Date(Date.now() + 3600 * 1000); return Style.formatTime(d); }
    function duration(m) { const h = Math.floor(m / 60), r = m % 60; return h > 0 ? Words.tr("{h} h", { h: h }) + (r ? " " + Words.tr("{m} min", { m: r }) : "") : Words.tr("{m} min", { m: r }); }
    readonly property string powerWords: {
        const b = poll.battery;
        if (b < 0) return "";
        if (poll.charging) return Words.tr("Charging · {percent}%", { percent: b });
        if (st.charge === "full") return Words.tr("Full · plugged in");
        return (st.left ?? -1) > 0 ? Words.tr("{percent}% · about {time} left", { percent: b, time: duration(st.left) }) : Words.tr("{percent}% on battery", { percent: b });
    }

    // The sound and brightness follow a drag at most every 60 ms.
    property int wantVolume: -1
    property int wantBright: -1
    Timer {
        id: levelTimer; interval: 60
        onTriggered: {
            if (quick.wantVolume >= 0) {
                Quickshell.execDetached(["sh", "-c", 'wpctl set-mute @DEFAULT_AUDIO_SINK@ 0; wpctl set-volume -l 1.0 @DEFAULT_AUDIO_SINK@ "$1%"', "_", String(quick.wantVolume)]);
                quick.wantVolume = -1; pollSoon.restart();
            }
            if (quick.wantBright >= 0) {
                Quickshell.execDetached(["brightnessctl", "-q", "set", quick.wantBright + "%"]);
                quick.st = Object.assign({}, quick.st, { brightness: quick.wantBright }); quick.wantBright = -1;
            }
        }
    }
    Timer { id: pollSoon; interval: 150; onTriggered: quick.poll.refresh() }
    // Capture starts once the Core has closed, so the Core is not in the picture.
    property var captureArgv: []
    function capture(argv) { captureArgv = argv; core.close(); captureTimer.restart(); }
    Timer { id: captureTimer; interval: 350; onTriggered: Quickshell.execDetached(quick.captureArgv) }

    Keys.onPressed: event => {
        if (event.key === Qt.Key_Alt) { if (stopping && firmwareOffered) { altHeld = true; } return; }
        if (event.key === Qt.Key_Escape) {
            if (stopping || history) { stopping = false; history = false; armed = ""; altHeld = false; } else core.close();
            event.accepted = true;
        } else if (event.text.length === 1 && event.text > " " && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))) {
            core.search(event.text);
            event.accepted = true;
        }
    }

    Column {
        id: column
        x: Style.stepBlock; y: Style.stepBlock
        width: parent.width - 2 * Style.stepBlock
        spacing: Style.stepGroup

        // What the computer is running on, then Everything today, Ask and agents, lock and power: four discs of one shape.
        Item {
            width: parent.width; height: Math.max(Style.space(38), headWords.implicitHeight)
            Column {
                id: headWords
                anchors { left: parent.left; right: headActions.left; rightMargin: Style.space(10); verticalCenter: parent.verticalCenter }
                spacing: Style.space(2)
                Label { width: parent.width; text: quick.stopping ? Words.tr("Stop for now") : quick.history ? Words.tr("Battery") : Words.tr("Quick settings"); font.pixelSize: Style.heading; font.weight: Font.DemiBold }
                Label { id: powerLine; width: parent.width; text: quick.stopping ? Words.tr("Open apps are asked to close first") : quick.powerWords; visible: text !== ""; font.pixelSize: Style.caption; dim: Style.textDim }
            }
            // The battery's words open what used it; a chevron, centred on their line, says they can.
            MouseArea {
                visible: !quick.stopping && quick.poll.battery >= 0
                x: 0; y: headWords.y + powerLine.y; width: headActions.x - Style.space(10); height: powerLine.height
                hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                Accessible.role: Accessible.Button
                Accessible.name: quick.history ? Words.tr("Back to Quick settings") : Words.tr("What used the battery")
                Accessible.onPressAction: quick.history = !quick.history
                onClicked: quick.history = !quick.history
                Icon {
                    x: Math.min(powerMetrics.advanceWidth + Style.stepTight, parent.width - width); anchors.verticalCenter: parent.verticalCenter
                    name: "chevron"; size: Style.iconSmall; rotation: quick.history ? 270 : 90
                    color: Theme.withAlpha(Theme.foreground, parent.containsMouse ? Style.textDim : Style.textFaint)
                }
                TextMetrics { id: powerMetrics; font.family: Style.uiFamily; font.pixelSize: Style.caption; font.weight: Font.Medium; text: quick.powerWords }
            }
            Row {
                id: headActions
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                spacing: Style.space(6)
                // What your apps said today: reached many times a day, unlike the profile picture (in the Palette,
                // "profile picture"). The same disc as its neighbours: one shape in the header.
                Pressable {
                    visible: !quick.stopping && !quick.history
                    width: Style.space(36); height: width; radius: width / 2
                    accessibleName: Words.tr("Everything today"); raised: true; rim: false
                    color: pressed ? Theme.tint(Style.fillPressed) : hovered ? Theme.tint(Style.fillRest + Style.fillHover) : Theme.tint(Style.fillRest)
                    onClicked: quick.core.messages()
                    // Earlier today's mark, not the bell: the bell is Do not disturb's, two discs below.
                    Icon { anchors.centerIn: parent; name: "history"; size: Style.iconSmall; color: Theme.withAlpha(Theme.foreground, 0.85) }
                }
                Pressable {
                    width: Style.space(36); height: width; radius: width / 2
                    accessibleName: Words.tr("Ask and agents"); raised: true; rim: false
                    color: pressed ? Theme.tint(Style.fillPressed) : hovered ? Theme.tint(Style.fillRest + Style.fillHover) : Theme.tint(Style.fillRest)
                    onClicked: quick.core.cockpit()
                    Icon { anchors.centerIn: parent; name: "pulse"; size: Style.iconSmall; color: Theme.withAlpha(Theme.foreground, 0.85) }
                }
                Pressable {
                    width: Style.space(36); height: width; radius: width / 2
                    accessibleName: Words.tr("Lock"); raised: true; rim: false
                    color: pressed ? Theme.tint(Style.fillPressed) : hovered ? Theme.tint(Style.fillRest + Style.fillHover) : Theme.tint(Style.fillRest)
                    onClicked: { Quickshell.execDetached(["takumi", "lock"]); quick.core.close(); }
                    Icon { anchors.centerIn: parent; name: "lock"; size: Style.iconSmall; color: Theme.withAlpha(Theme.foreground, 0.85) }
                }
                Pressable {
                    width: Style.space(36); height: width; radius: width / 2
                    accessibleName: quick.stopping ? Words.tr("Back to Quick settings") : Words.tr("Sleep, restart, shut down or log out"); raised: true; rim: false
                    selected: quick.stopping   // on: the accent's wash and hairline, as a disc that is on
                    color: quick.stopping ? Theme.accentTint(Style.fillTileOn) : pressed ? Theme.tint(Style.fillPressed) : hovered ? Theme.tint(Style.fillRest + Style.fillHover) : Theme.tint(Style.fillRest)
                    onClicked: { quick.stopping = !quick.stopping; quick.history = false; quick.armed = ""; }
                    Icon { anchors.centerIn: parent; name: quick.stopping ? "cross" : "power"; size: Style.iconSmall; color: quick.stopping ? Theme.accent : Theme.withAlpha(Theme.foreground, 0.85) }
                }
            }
        }

        Grid {
            id: tiles
            visible: !quick.aside
            columns: Style.switchColumns
            columnSpacing: Style.stepTight; rowSpacing: Style.stepItem
            readonly property real cell: (width - columnSpacing * (columns - 1)) / columns
            width: parent.width

            Tile {
                width: parent.cell
                // A computer with no Wi-Fi card on a cable: the tile is the network, and a press opens Connections.
                readonly property bool cabled: quick.st.wifi === "" && quick.poll.link === "wired"
                icon: cabled ? "wired" : quick.st.wifi === "off" ? "wifiOff" : "wifi"; label: cabled ? Words.tr("Network") : Words.tr("Wi-Fi")
                available: quick.st.wifi !== "" || cabled
                on: !cabled && quick.st.wifi === "on"   // a cable is a fact, not a switch: its disc stays unlit
                detail: cabled ? Words.tr("Wired") : quick.st.wifi === undefined ? "" : !available ? Words.tr("Not available") : quick.st.wifi === "off" ? Words.tr("Off") : (quick.st.ssid || Words.tr("Not connected"))
                more: true
                onToggled: cabled ? quick.core.network() : quick.change({ wifi: on ? "off" : "on", ssid: on ? "" : quick.st.ssid }, ["takumi", "switch", "wifi"])
                onMoreRequested: quick.core.network()
            }
            Tile {
                width: parent.cell
                icon: "bt"; label: Words.tr("Bluetooth")
                available: quick.st.bt !== ""
                on: quick.st.bt === "on"
                detail: quick.st.bt === undefined ? "" : !available ? Words.tr("Not available") : quick.st.bt === "off" ? Words.tr("Off")
                      : (quick.st.btCount ?? 0) > 1 ? Words.tr("{name} and {n} more", { name: quick.st.btDevice, n: quick.st.btCount - 1 }) : (quick.st.btDevice || Words.tr("On"))
                more: available
                onToggled: quick.change({ bt: on ? "off" : "on" }, ["takumi", "switch", "bluetooth"])
                onMoreRequested: quick.core.network()
            }
            Tile {
                width: parent.cell
                icon: quick.st.dnd ? "bellOff" : "bell"; label: Words.tr("Do not disturb")
                on: quick.st.dnd === true
                detail: quick.st.dnd === undefined ? "" : !on ? Words.tr("Off")
                      : (quick.core.noticesHeld ?? 0) > 0 ? Words.tr("{n} held", { n: quick.core.noticesHeld }) : Words.tr("Urgent only")
                onToggled: quick.change({ dnd: !on }, ["takumi", "switch", "dnd"])
            }
            Tile {
                width: parent.cell
                icon: "moon"; label: Words.tr("Night light")
                on: quick.st.night === true
                detail: quick.st.night === undefined ? "" : !on ? Words.tr("Off") : quick.st.nightMode === "schedule" ? Words.tr("Dusk to dawn") : Words.tr("All day")
                more: true
                onToggled: quick.change({ night: !on, nightMode: on ? "off" : "on" }, ["takumi", "switch", "nightlight"])
                onMoreRequested: quick.core.search("night light")
            }
            Tile {
                width: parent.cell
                icon: "cup"; label: Words.tr("Stay awake")
                on: !!quick.st.awake
                detail: quick.st.awake === undefined ? "" : on ? Words.tr("Until {time}", { time: quick.st.awake }) : Words.tr("Off")
                more: true
                onToggled: quick.change({ awake: on ? "" : quick.inHour() }, on ? ["takumi", "power", "awake", "stop"] : ["takumi", "power", "awake", "60"])
                onMoreRequested: quick.core.search("power")
            }
            Tile {
                width: parent.cell
                icon: quick.poll.micMuted ? "micOff" : "mic"; label: Words.tr("Microphone")
                on: !quick.poll.micMuted
                detail: quick.poll.micMuted ? Words.tr("Muted") : quick.poll.micInUse ? Words.tr("In use") : Words.tr("On")
                more: true
                onToggled: { Quickshell.execDetached(["takumi", "audio", "mic", "toggle"]); pollSoon.restart(); }
                onMoreRequested: quick.core.search("microphone")
            }
            Tile {
                width: parent.cell
                icon: quick.st.profile === "power-saver" ? "leaf" : "bolt"; label: Words.tr("Power mode")
                available: quick.st.profiles === undefined || quick.st.profiles.length > 0
                on: !!quick.st.profile && quick.st.profile !== "balanced"
                detail: quick.st.profiles === undefined ? "" : !available ? Words.tr("Not available") : (quick.profileNames[quick.st.profile] ?? "")
                more: available
                onToggled: { const p = quick.nextProfile(); if (p) quick.change({ profile: p }, ["takumi", "power", "profile", p]); }
                onMoreRequested: quick.core.search("power")
            }
            Tile {
                width: parent.cell
                icon: "sun"; label: Words.tr("Look")
                on: false
                detail: Theme.title   // the theme in use, by its own name; the phase is the gallery's to say
                more: true
                onToggled: quick.core.search("theme")
                onMoreRequested: quick.core.search("theme")
            }
        }

        Column {
            visible: !quick.aside
            width: parent.width
            spacing: Style.tileGap
            Row {
                width: parent.width
                visible: quick.poll.volume >= 0
                spacing: Style.tileGap
                Level {
                    width: parent.width - soundMore.width - parent.spacing
                    icon: quick.poll.muted || quick.poll.volume === 0 ? "mute" : "vol"
                    iconAction: true
                    label: Words.tr("Volume")
                    value: quick.poll.volume
                    // The output by its short name ("Speakers", not "MacBook Pro Speakers" cut short): SoundName.js.
                    detail: quick.poll.muted ? Words.tr("Muted") : (Words.tr(SoundName.shortName(quick.st.output, "out")) || label)
                    onMoved: v => { quick.wantVolume = v; if (!levelTimer.running) levelTimer.start(); }
                    onIconClicked: { Quickshell.execDetached(["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", "toggle"]); pollSoon.restart(); }
                }
                Pressable {
                    id: soundMore
                    width: Style.levelHeight; height: Style.levelHeight; radius: height / 2
                    accessibleName: Words.tr("Sound outputs and app volumes"); raised: true; rim: false
                    color: pressed ? Theme.tint(Style.fillPressed) : hovered ? Theme.tint(Style.fillRest + Style.fillHover) : Theme.tint(Style.fillRest)
                    onClicked: quick.core.sound()
                    Icon { anchors.centerIn: parent; name: "chevron"; size: Style.iconSmall; color: Theme.withAlpha(Theme.foreground, Style.textDim) }
                }
            }
            // Mirroring lives in Displays (Extend or Mirror), not as a ninth switch on a ragged third row.
            // Without a backlight to drag, two screens or more still get their door: a capsule saying how many,
            // and whether this one is copied, that opens Displays.
            Pressable {
                id: screensDoor
                visible: (quick.st.brightness ?? -1) < 0 && (quick.st.screens ?? 1) > 1
                width: parent.width; height: Style.levelHeight; radius: height / 2
                accessibleName: Words.tr("Displays") + ", " + screensWords.text; raised: true; rim: false
                activeFocusOnTab: true
                color: pressed ? Theme.tint(Style.fillPressed) : hovered ? Theme.tint(Style.fillRest + Style.fillHover) : Theme.tint(Style.fillRest)
                onClicked: quick.core.display()
                Keys.onPressed: event => { if (event.key === Qt.Key_Space || event.key === Qt.Key_Return || event.key === Qt.Key_Enter) { screensDoor.clicked(); event.accepted = true; } }
                FocusRing {}
                Icon { x: (parent.height - size) / 2; anchors.verticalCenter: parent.verticalCenter; name: "display"; size: Style.iconSmall; color: Theme.foreground }
                Label {
                    id: screensWords
                    x: parent.height; anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - x - parent.height
                    text: quick.st.mirror === "on" ? Words.tr("{n} screens · mirroring this one", { n: quick.st.screens ?? 2 })
                                                   : Words.tr("{n} screens · extended", { n: quick.st.screens ?? 2 })
                    font.pixelSize: Style.caption; dim: Style.textDim
                }
                Icon { x: parent.width - (parent.height + size) / 2; anchors.verticalCenter: parent.verticalCenter; name: "chevron"; size: Style.iconSmall; color: Theme.withAlpha(Theme.foreground, Style.textDim) }
            }
            Row {
                width: parent.width
                visible: (quick.st.brightness ?? -1) >= 0
                spacing: Style.tileGap
                Level {
                    width: parent.width - displayMore.width - parent.spacing
                    icon: "sun"
                    label: Words.tr("Brightness")
                    detail: label
                    value: quick.st.brightness ?? 0
                    onMoved: v => { quick.wantBright = v; if (!levelTimer.running) levelTimer.start(); }
                }
                Pressable {
                    id: displayMore
                    width: Style.levelHeight; height: Style.levelHeight; radius: height / 2
                    accessibleName: Words.tr("Displays"); raised: true; rim: false
                    color: pressed ? Theme.tint(Style.fillPressed) : hovered ? Theme.tint(Style.fillRest + Style.fillHover) : Theme.tint(Style.fillRest)
                    onClicked: quick.core.display()
                    Icon { anchors.centerIn: parent; name: "chevron"; size: Style.iconSmall; color: Theme.withAlpha(Theme.foreground, Style.textDim) }
                }
            }
        }

        // What is playing, while something has a song in it.
        NowPlaying {
            visible: !quick.aside && player !== null
            width: parent.width
            active: quick.active
            niri: quick.niri
            core: quick.core
        }

        // What used the battery: the last day and the time on battery, in place of the switches.
        BatteryHistory {
            visible: quick.history
            core: quick.core
            active: quick.active && quick.history
            width: parent.width
        }

        // The four ways to stop. The three that close your apps ask for a second press. Alt held turns Restart
        // into a restart into the firmware's settings, where the computer offers one.
        Column {
            visible: quick.stopping
            width: parent.width
            spacing: Style.rowGap
            Repeater {
                model: [
                    { id: "sleep",   icon: "moon",    title: Words.tr("Sleep"),     detail: Words.tr("Lock, then sleep; everything stays open"), again: "", run: ["takumi", "power", "sleep"],   asks: false },
                    quick.altHeld
                        ? { id: "firmware", icon: "restart", title: Words.tr("Restart into firmware settings"), detail: Words.tr("Close every app and start in this computer’s own setup"), again: Words.tr("Press again to restart into firmware settings"), run: ["takumi", "power", "restart", "firmware"], asks: true }
                        : { id: "restart", icon: "restart", title: Words.tr("Restart"),   detail: Words.tr("Close every app and start again"), again: Words.tr("Press again to restart"), run: ["takumi", "power", "restart"], asks: true },
                    { id: "off",     icon: "power",   title: Words.tr("Shut down"), detail: Words.tr("Close every app and turn off"), again: Words.tr("Press again to shut down"), run: ["takumi", "power", "off"],     asks: true },
                    { id: "logout",  icon: "logout",  title: Words.tr("Log out"),   detail: Words.tr("Close every app and end the session"), again: Words.tr("Press again to log out"), run: ["takumi", "power", "logout"],  asks: true }
                ]
                delegate: Pressable {
                    id: way
                    required property var modelData
                    readonly property bool isArmed: quick.armed === modelData.id
                    width: parent.width; height: Style.rowHeight
                    accessibleName: modelData.title + ". " + (isArmed ? modelData.again : modelData.detail)
                    activeFocusOnTab: true
                    selected: isArmed || activeFocus
                    onClicked: { forceActiveFocus(); way.go(); }
                    onActiveFocusChanged: { if (!activeFocus && isArmed) quick.armed = ""; }
                    Keys.onPressed: event => {
                        if (event.key !== Qt.Key_Return && event.key !== Qt.Key_Enter && event.key !== Qt.Key_Space) return;
                        event.accepted = true;
                        if (!event.isAutoRepeat) way.go();
                    }
                    function go() {
                        if (modelData.asks && !isArmed) { quick.armed = modelData.id; return; }
                        quick.armed = ""; quick.core.close();
                        Quickshell.execDetached(modelData.run);
                    }
                    Rectangle {
                        x: Style.space(10); anchors.verticalCenter: parent.verticalCenter
                        width: Style.iconSlot; height: width; radius: Style.slotRadius
                        // Armed, it waits on your second press: amber, not the accent.
                        color: way.isArmed ? Theme.withAlpha(Theme.waiting, Style.fillSlotCurrent) : Theme.tint(0.06)
                        Icon { anchors.centerIn: parent; name: way.modelData.icon; color: way.isArmed ? Theme.waiting : Theme.tint(0.72) }
                    }
                    Column {
                        x: Style.space(10) + Style.iconSlot + Style.space(12)
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - x - Style.space(12)
                        Label { width: parent.width; text: way.modelData.title; font.pixelSize: Style.subtitle }
                        Label {
                            width: parent.width; font.pixelSize: Style.caption
                            text: way.isArmed ? way.modelData.again : way.modelData.detail
                            color: way.isArmed ? Theme.waitingText : Theme.withAlpha(Theme.foreground, Style.textMicro)
                        }
                    }
                }
            }
        }

        // Capture: a screenshot, a recording (Stop while one runs), a colour, the words in an area.
        Row {
            id: capRow
            visible: !quick.aside
            // What the four ask for together; what is left over is shared, so each word has the same room around it.
            readonly property real asked: { let sum = 0; for (let i = 0; i < caps.count; i++) sum += caps.itemAt(i)?.want ?? 0; return sum; }
            width: parent.width
            spacing: Style.tileGap
            Repeater {
                id: caps
                model: [
                    { icon: "shot",  label: Words.tr("Screenshot"), run: ["takumi", "screen", "shot"] },
                    { icon: "video", label: quick.poll.recording ? Words.tr("Stop") : Words.tr("Record"), stop: quick.poll.recording, run: ["takumi", "screen", "record"] },
                    { icon: "drop",  label: Words.tr("Colour"), run: ["takumi", "screen", "colour"] },
                    { icon: "quote", label: Words.tr("Text"), run: ["takumi", "screen", "text"] }
                ]
                delegate: Pressable {
                    id: cap
                    required property var modelData
                    readonly property bool stop: modelData.stop === true
                    // A capsule, as the levels above it are: the panel is discs and capsules throughout.
                    // Each as wide as its word asks, in the language it is in: "Screenshot" is longer than "Text".
                    readonly property real want: capWord.implicitWidth + Style.iconSmall + Style.space(5)
                    width: want + (parent.width - Style.tileGap * 3 - capRow.asked) / 4; height: Style.space(38)
                    radius: height / 2
                    accessibleName: stop ? Words.tr("Stop recording") : modelData.label; raised: true; rim: false
                    activeFocusOnTab: true
                    color: pressed ? Theme.tint(Style.fillPressed) : hovered ? Theme.tint(Style.fillRest + Style.fillHover) : Theme.tint(Style.fillRest)
                    onClicked: stop ? Quickshell.execDetached(["takumi", "screen", "record", "stop"]) : quick.capture(modelData.run)
                    Keys.onPressed: event => { if (event.key === Qt.Key_Space || event.key === Qt.Key_Return || event.key === Qt.Key_Enter) { cap.clicked(); event.accepted = true; } }
                    FocusRing {}
                    Row {
                        anchors.centerIn: parent
                        spacing: Style.space(5)
                        Icon { anchors.verticalCenter: parent.verticalCenter; name: cap.modelData.icon; size: Style.iconSmall; color: cap.stop ? Theme.waiting : Theme.withAlpha(Theme.foreground, 0.85) }
                        // A long word (German's "Bildschirmfoto") ends in an ellipsis within its capsule; the text never goes under the 12 px floor.
                        Label {
                            id: capWord
                            anchors.verticalCenter: parent.verticalCenter; text: cap.modelData.label; font.pixelSize: Style.caption
                            width: Math.min(implicitWidth, cap.width - Style.iconSmall - Style.space(5) - Style.space(8))
                            fontSizeMode: Text.HorizontalFit; minimumPixelSize: Style.micro
                            color: cap.stop ? Theme.waitingText : Theme.withAlpha(Theme.foreground, Style.textDim)
                        }
                    }
                }
            }
        }

    }
}
