// Connections, the Core grown from Quick settings' Wi-Fi and Bluetooth: the networks in reach and how strong
// each is, sharing this Wi-Fi as a code to scan, the VPN, and the paired devices, each a press to connect or
// let go. Wi-Fi and Bluetooth each have their switch (Parts/Switch.qml) beside their heading, so either can be
// turned on or off here without going back to Quick settings. The network you are on is marked as the Palette marks
// its current row (DeckRow). Esc goes back to Quick settings.
import QtQuick
import Quickshell
import Quickshell.Io
import "../Look"
import "../Parts"

FocusScope {
    id: net
    required property var core
    required property var poll
    property bool active: false
    property int most: Style.coreSurface   // the room it has on this screen (Core.qml)
    implicitWidth: Style.deckWidth
    implicitHeight: Math.min(most, column.implicitHeight + 2 * Style.stepBlock)

    property var wifiRows: []
    property var btRows: []
    // The radios, as takumi switch state says (the same reading as Quick settings): "on", "off", or "" with none.
    property var st: ({})
    property real changedAt: 0
    property real readAt: 0

    PanelRefresh { active: net.active; onRequested: net.refreshAll() }
    onActiveChanged: if (active) { Qt.callLater(() => { if (net.active) net.forceActiveFocus(); }); }
    function refreshAll() {
        if (!wifiProc.running) { wifiProc.buf = []; wifiProc.running = true; }
        if (!btProc.running) { btProc.buf = []; btProc.running = true; }
        if (!stateProc.running) { readAt = Date.now(); stateProc.running = true; }
    }
    // A switch shows its new state at once; the lists and the real state are read again a moment later.
    function flip(key, argv) {
        const next = Object.assign({}, st);
        next[key] = st[key] === "on" ? "off" : "on";
        st = next; changedAt = Date.now();
        Quickshell.execDetached(argv);
        settle.restart();
    }
    Process {
        id: stateProc
        command: ["takumi", "switch", "state"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (net.readAt < net.changedAt) return;
                try { net.st = JSON.parse(this.text); } catch (e) {}
            }
        }
    }

    // A section's heading, its switch at the end of the line.
    component Heading: Item {
        id: head
        property string text: ""
        property bool on: false
        signal flipped()
        width: parent.width; height: Style.space(24)
        DeckLabel { anchors.verticalCenter: parent.verticalCenter; micro: true; text: head.text }
        Switch {
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            name: head.text; checked: head.on
            onToggled: head.flipped()
        }
    }

    Process {
        id: wifiProc
        property var buf: []
        command: ["takumi", "palette", "index", "wifi", "wifi"]
        stdout: SplitParser { onRead: line => { try { wifiProc.buf.push(JSON.parse(line)); } catch (e) {} } }
        onExited: net.wifiRows = wifiProc.buf.filter(r => String(r.id ?? "").startsWith("wifi:") && r.id !== "wifi:off" && r.id !== "wifi:hidden").slice(0, 5)
    }
    Process {
        id: btProc
        property var buf: []
        command: ["takumi", "palette", "bluetooth", "bluetooth"]
        stdout: SplitParser { onRead: line => { try { btProc.buf.push(JSON.parse(line)); } catch (e) {} } }
        onExited: net.btRows = btProc.buf.filter(r => r.kind === "Bluetooth" && r.id !== "bt:off" && r.id !== "bt:on").slice(0, 4)
    }
    // A device takes seconds to answer: its row says so from the press until the command ends.
    property string trying: ""
    Process { id: btDoer; onExited: { net.trying = ""; net.refreshAll(); net.poll.refresh(); } }
    Timer { id: settle; interval: 800; onTriggered: { net.refreshAll(); net.poll.refresh(); } }

    Keys.onPressed: event => {
        if (scroll.key(event)) event.accepted = true;
        else if (event.key === Qt.Key_Escape || event.key === Qt.Key_Left || event.key === Qt.Key_Backspace) {
            core.quick(); event.accepted = true;
        } else if (event.text.length === 1 && event.text > " " && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))) {
            core.search(event.text); event.accepted = true;
        }
    }

    DeckScroll {
        id: scroll
        tall: column.implicitHeight + 2 * Style.stepBlock
        Column {
            id: column
            x: Style.stepBlock; y: Style.stepBlock
            width: parent.width - 2 * Style.stepBlock
            spacing: Style.stepGroup

            DeckHead {
                title: Words.tr("Connections"); back: Words.tr("Back to Quick settings")
                onReturned: net.core.quick()
                DeckButton { visible: net.poll.link === "wifi"; text: Words.tr("Share Wi-Fi"); accessibleName: Words.tr("Share Wi-Fi QR code"); onClicked: net.core.search("share wifi") }
                DeckButton { on: net.poll.vpn !== ""; text: on ? net.poll.vpn : "VPN"; accessibleName: Words.tr("VPN settings"); onClicked: net.core.search("vpn") }
            }

            // Wi-Fi networks
            Column {
                visible: net.wifiRows.length > 0 || net.st.wifi === "on" || net.st.wifi === "off"
                width: parent.width; spacing: Style.stepTight
                Heading {
                    visible: net.st.wifi === "on" || net.st.wifi === "off"
                    text: Words.tr("Wi-Fi"); on: net.st.wifi === "on"
                    onFlipped: net.flip("wifi", ["takumi", "switch", "wifi"])
                }
                DeckLabel { visible: !(net.st.wifi === "on" || net.st.wifi === "off"); micro: true; text: Words.tr("Wi-Fi") }
                DeckGroup {
                    visible: wifiList.count > 0
                    Repeater {
                        id: wifiList
                        model: net.st.wifi === "off" ? [] : net.wifiRows
                        delegate: DeckRow {
                            id: wRow
                            required property var modelData
                            required property int index
                            readonly property bool none: modelData.id === "wifi:none"   // no Wi-Fi card: a line of words, not a network
                            readonly property bool isOn: !none && String(modelData.subtitle ?? "").startsWith("Connected")   // words: reads the Palette row's English, not shown
                            height: Style.rowHeight
                            current: isOn
                            accessibleName: (modelData.title ?? "") + ". " + (modelData.subtitle ?? "")
                            onClicked: if (!wRow.none) net.core.search(wRow.isOn ? "share wifi" : (wRow.modelData.title ?? "wifi"))
                            Item {
                                id: sig; x: Style.stepGroup; anchors.verticalCenter: parent.verticalCenter
                                width: Style.iconSmall; height: Style.iconSmall
                                SignalIcon {
                                    visible: !wRow.none
                                    bars: wRow.modelData.bars ?? 3; size: Style.iconSmall
                                    color: wRow.isOn ? Theme.accent : Theme.withAlpha(Theme.foreground, 0.78)
                                }
                                Icon { visible: wRow.none; name: "wired"; size: Style.iconSmall; color: Theme.withAlpha(Theme.foreground, 0.78) }
                            }
                            Column {
                                anchors { left: sig.right; leftMargin: Style.space(10); right: parent.right; rightMargin: Style.stepGroup; verticalCenter: parent.verticalCenter }
                                Label { width: parent.width; text: wRow.modelData.title ?? ""; font.weight: wRow.isOn ? Font.DemiBold : Font.Medium }
                                Label { width: parent.width; text: wRow.modelData.subtitle ?? ""; font.pixelSize: Style.caption; dim: Style.textDim }
                            }
                        }
                    }
                }
            }

            // Bluetooth devices
            Column {
                visible: net.btRows.length > 0 || net.st.bt === "on" || net.st.bt === "off"
                width: parent.width; spacing: Style.stepTight
                Heading {
                    visible: net.st.bt === "on" || net.st.bt === "off"
                    text: Words.tr("Bluetooth"); on: net.st.bt === "on"
                    onFlipped: net.flip("bt", ["takumi", "switch", "bluetooth"])
                }
                DeckLabel { visible: !(net.st.bt === "on" || net.st.bt === "off"); micro: true; text: Words.tr("Bluetooth") }
                DeckGroup {
                    visible: btList.count > 0
                    Repeater {
                        id: btList
                        model: net.st.bt === "off" ? [] : net.btRows
                        delegate: DeckRow {
                            id: bRow
                            required property var modelData
                            required property int index
                            readonly property bool isOn: String(modelData.subtitle ?? "").startsWith("Connected")   // words: reads the Palette row's English, not shown
                            readonly property bool busy: btDoer.running && net.trying === modelData.id
                            height: Style.rowHeight
                            current: isOn
                            accessibleName: (modelData.title ?? "") + ". " + (modelData.subtitle ?? "")
                            onClicked: {
                                if (bRow.modelData.converse) net.core.search("bluetooth");
                                else if (bRow.modelData.run && !btDoer.running) { net.trying = bRow.modelData.id; btDoer.command = bRow.modelData.run; btDoer.running = true; }
                            }
                            Icon {
                                id: bIc; x: Style.stepGroup; anchors.verticalCenter: parent.verticalCenter
                                name: bRow.modelData.glyph || "bt"; size: Style.iconSmall
                                color: bRow.isOn ? Theme.accent : Theme.withAlpha(Theme.foreground, 0.78)
                            }
                            Column {
                                anchors { left: bIc.right; leftMargin: Style.space(10); right: parent.right; rightMargin: Style.stepGroup; verticalCenter: parent.verticalCenter }
                                Label { width: parent.width; text: bRow.modelData.title ?? ""; font.weight: bRow.isOn ? Font.DemiBold : Font.Medium }
                                Label { width: parent.width; text: bRow.busy ? (bRow.isOn ? Words.tr("Disconnecting…") : Words.tr("Connecting…")) : bRow.modelData.subtitle ?? ""; font.pixelSize: Style.caption; dim: Style.textDim }
                            }
                        }
                    }
                }
            }
        }
    }
}
