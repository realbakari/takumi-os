// Sound, the Core grown from Quick settings' chevron: where sound goes (and, for Bluetooth, how well), each
// app's volume, the microphone, and what is playing. The outputs share one surface and the microphones another
// (DeckGroup, DeckRow), the one in use marked as the Palette marks its current row. Esc goes back to Quick settings.
import QtQuick
import Quickshell
import Quickshell.Io
import "../Look"
import "../Parts"
import "SoundName.js" as SoundName

FocusScope {
    id: deck
    required property var core
    required property var poll
    property var niri: null
    property bool active: false
    implicitWidth: Style.soundWidth
    implicitHeight: Math.min(Style.coreSurface, column.implicitHeight + Style.space(32))

    property var audio: ({ outputs: [], inputs: [], streams: [] })
    // Keep the same delegates across polls so focus and a grabbed slider survive
    // volume updates. Never swap the target underneath a press.
    function busy() {
        if (settle.running) return true;
        for (const rows of [outputs, streams, inputs]) {
            for (let i = 0; i < rows.count; i++) {
                const row = rows.itemAt(i);
                if (row && row.held) return true;
            }
        }
        return false;
    }
    onActiveChanged: { if (active) { read(); Qt.callLater(() => deck.forceActiveFocus()); } else micProc.running = false; }
    function read() { if (active && !reader.running && !busy()) reader.running = true; }
    function applyState(next) {
        if (!active || busy()) return;
        if (JSON.stringify(audio) !== JSON.stringify(next)) audio = next;
    }
    function act(verb, node, value) {
        const args = ["takumi", "audio", verb, String(node.id)];
        if (value !== undefined) args.push(String(value));
        if (node.serial !== undefined) args.push(String(node.serial));
        Quickshell.execDetached(args);
        settle.restart();
    }
    Process {
        id: reader
        command: ["takumi", "audio", "state", "--json"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { deck.applyState(JSON.parse(this.text)); } catch (e) {}
            }
        }
    }
    Timer { interval: 2000; repeat: true; running: deck.active; onTriggered: deck.read() }

    // Test the microphone: five seconds of it heard, then let go; closing the deck lets it go at once.
    property real micLevel: 0
    readonly property bool hearing: micProc.running
    function hearMic() { if (!micProc.running) { micLevel = 0; micProc.running = true; } }
    Process {
        id: micProc
        command: ["takumi", "audio", "level", "--mic"]
        stdout: SplitParser { onRead: line => { const v = Number(String(line).split(" ")[1]); if (isFinite(v)) deck.micLevel = v; } }
    }
    Timer { id: settle; interval: 450; onTriggered: { deck.read(); deck.poll.refresh(); } }

    Keys.onPressed: event => {
        if (event.key === Qt.Key_Escape || event.key === Qt.Key_Left || event.key === Qt.Key_Backspace) {
            core.quick(); event.accepted = true;
        } else if (event.text.length === 1 && event.text > " " && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))) {
            core.search(event.text); event.accepted = true;
        }
    }

    Column {
        id: column
        x: Style.space(16); y: Style.space(16)
        width: parent.width - Style.space(32)
        spacing: Style.space(12)

        Item {
            width: parent.width; height: Style.space(34)
            Row {
                anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                spacing: Style.space(10)
                Pressable {
                    width: Style.space(30); height: width; radius: width / 2
                    accessibleName: Words.tr("Back to Quick settings"); raised: true; rim: false
                    color: pressed ? Theme.tint(Style.fillPressed) : hovered ? Theme.tint(Style.fillRest + Style.fillHover) : Theme.tint(Style.fillRest)
                    onClicked: deck.core.quick()
                    Icon { anchors.centerIn: parent; name: "chevron"; size: Style.iconSmall; rotation: 180 }
                }
                Label { anchors.verticalCenter: parent.verticalCenter; text: Words.tr("Sound"); font.pixelSize: Style.heading; font.weight: Font.DemiBold }
            }
            Pressable {
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                width: moreLbl.implicitWidth + Style.space(18); height: Style.space(26); radius: height / 2
                accessibleName: Words.tr("All sound settings")
                color: pressed ? Theme.tint(Style.fillPressed) : hovered ? Theme.tint(Style.fillRest + Style.fillHover) : Theme.tint(Style.fillRest)
                onClicked: deck.core.search("sound")
                Label { id: moreLbl; anchors.centerIn: parent; text: Words.tr("Quality & tuning"); font.pixelSize: Style.caption; color: Theme.accent }
            }
        }

        // Outputs
        Column {
            visible: (deck.audio.outputs ?? []).length > 0
            width: parent.width; spacing: Style.space(4)
            Label { micro: true; text: Words.tr("Output") }
            DeckGroup {
                Repeater {
                    id: outputs
                    model: Math.min(4, (deck.audio.outputs ?? []).length)
                    delegate: DeckRow {
                        id: outDev
                        required property int index
                        readonly property var modelData: deck.audio.outputs?.[index] ?? {}
                        readonly property bool held: pressed
                        readonly property bool isCur: !!modelData.default
                        height: Style.rowHeightCompact
                        current: isCur
                        above: index > 0 ? outputs.itemAt(index - 1) : null
                        accessibleName: (modelData.plain ?? "") + (isCur ? ", active output" : "")
                        onClicked: deck.act("output", modelData)
                        Icon { id: outIcon; x: Style.space(12); anchors.verticalCenter: parent.verticalCenter; name: outDev.modelData.glyph || "vol"; size: Style.iconSmall
                               color: outDev.isCur ? Theme.accent : Theme.withAlpha(Theme.foreground, 0.78) }
                        Label {
                            anchors { left: outIcon.right; leftMargin: Style.space(10); right: outMeta.left; rightMargin: Style.space(8); verticalCenter: parent.verticalCenter }
                            text: SoundName.shortName(outDev.modelData.plain, "out"); font.weight: outDev.isCur ? Font.DemiBold : Font.Medium
                        }
                        Label {
                            id: outMeta
                            anchors { right: parent.right; rightMargin: Style.space(12); verticalCenter: parent.verticalCenter }
                            text: outDev.modelData.codecWords ? String(outDev.modelData.codecWords).split(" · ")[0] : (outDev.isCur ? (outDev.modelData.percent + "%") : "")
                            font.pixelSize: Style.caption; color: outDev.isCur ? Theme.accent : Theme.withAlpha(Theme.foreground, Style.textMicro)
                        }
                    }
                }
            }
        }

        // Per-app PipeWire stream sliders
        Column {
            visible: (deck.audio.streams ?? []).length > 0
            width: parent.width; spacing: Style.space(6)
            Label { micro: true; text: Words.tr("App volumes") }
            Repeater {
                id: streams
                model: Math.min(4, (deck.audio.streams ?? []).length)
                delegate: Level {
                    required property int index
                    readonly property var modelData: deck.audio.streams?.[index] ?? {}
                    id: stream
                    readonly property bool held: dragging || flush.running
                    property int pending: -1
                    Timer {
                        id: flush
                        interval: 60
                        onTriggered: deck.act("app", stream.modelData, stream.pending)
                    }
                    width: parent.width
                    icon: modelData.muted ? "mute" : "vol"
                    iconAction: true
                    label: modelData.app ?? Words.tr("App")
                    detail: modelData.app ?? Words.tr("App")
                    value: modelData.percent ?? 100
                    onMoved: v => { pending = v; if (!flush.running) flush.start(); }
                    onIconClicked: { flush.stop(); deck.act("app", modelData, modelData.muted ? "unmute" : "mute"); }
                }
            }
        }

        // Inputs
        Column {
            visible: (deck.audio.inputs ?? []).length > 0
            width: parent.width; spacing: Style.space(4)
            Label { micro: true; text: Words.tr("Microphone") }
            DeckGroup {
                Repeater {
                    id: inputs
                    model: Math.min(3, (deck.audio.inputs ?? []).length)
                    delegate: DeckRow {
                        id: inDev
                        required property int index
                        readonly property var modelData: deck.audio.inputs?.[index] ?? {}
                        readonly property bool held: pressed
                        readonly property bool isCur: !!modelData.default
                        height: Style.rowHeightCompact
                        current: isCur
                        above: index > 0 ? inputs.itemAt(index - 1) : null
                        accessibleName: (modelData.plain ?? "") + (isCur ? ", active microphone" : "")
                        onClicked: deck.act("input", modelData)
                        Icon { id: inIcon; x: Style.space(12); anchors.verticalCenter: parent.verticalCenter; name: inDev.modelData.muted ? "micOff" : "mic"; size: Style.iconSmall
                               color: inDev.isCur ? Theme.accent : Theme.withAlpha(Theme.foreground, 0.78) }
                        Label {
                            anchors { left: inIcon.right; leftMargin: Style.space(10); right: inDev.isCur ? micTest.left : parent.right; rightMargin: Style.space(12); verticalCenter: parent.verticalCenter }
                            text: SoundName.shortName(inDev.modelData.plain, "in"); font.weight: inDev.isCur ? Font.DemiBold : Font.Medium
                        }
                        // The microphone in use, heard: a press listens for five seconds (takumi audio level --mic) and
                        // shows how loud it hears you, then lets the microphone go. Never on its own: an open deck
                        // must not keep a microphone open.
                        Item {
                            id: micTest
                            visible: inDev.isCur
                            anchors { right: parent.right; rightMargin: Style.space(12); verticalCenter: parent.verticalCenter }
                            width: Style.space(96); height: Style.space(24)
                            Pressable {
                                visible: !deck.hearing
                                anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                                width: testLbl.implicitWidth + Style.space(18); height: parent.height; radius: height / 2
                                accessibleName: Words.tr("Test the microphone"); raised: true; rim: false; keyboard: true
                                onClicked: deck.hearMic()
                                Label { id: testLbl; anchors.centerIn: parent; text: Words.tr("Test"); font.pixelSize: Style.caption; dim: Style.textDim }
                            }
                            // What it hears: a capsule that fills with the level, the last half second's peak as a tick.
                            Rectangle {
                                visible: deck.hearing
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width; height: Style.space(6); radius: height / 2
                                color: Theme.tint(0.19)
                                Accessible.role: Accessible.ProgressBar
                                Accessible.name: Words.tr("Microphone level")
                                Rectangle {
                                    width: Math.max(height, parent.width * Math.min(1, Math.sqrt(deck.micLevel) * 1.6)); height: parent.height; radius: height / 2
                                    color: Theme.accent
                                }
                            }
                        }
                    }
                }
            }
        }

        NowPlaying {
            visible: player !== null
            width: parent.width
            active: deck.active
            niri: deck.niri
            core: deck.core
        }
    }
}
