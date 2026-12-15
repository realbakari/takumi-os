// Connections, the Core grown from Quick settings' Wi-Fi and Bluetooth: the networks in reach and how strong
// each is, sharing this Wi-Fi as a code to scan, the VPN, and the paired devices, each a press to connect or
// let go. Wi-Fi and Bluetooth each have their switch beside their heading, so either can be turned on or off
// here without going back to Quick settings. Esc goes back to Quick settings.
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
    implicitWidth: Style.netWidth
    implicitHeight: Math.min(Style.coreSurface, column.implicitHeight + Style.space(32))

    property var wifiRows: []
    property var btRows: []
    // The radios, as takumi switch state says (the same reading as Quick settings): "on", "off", or "" with none.
    property var st: ({})
    property real changedAt: 0
    property real readAt: 0

    onActiveChanged: if (active) { refreshAll(); Qt.callLater(() => net.forceActiveFocus()); }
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

    // A radio's switch: a capsule track with a knob, the accent while on. Space or Enter flips it.
    component RadioSwitch: Rectangle {
        id: sw
        property bool on: false
        property string name: ""
        signal flipped()
        width: Style.space(36); height: Style.space(20); radius: height / 2
        activeFocusOnTab: true
        color: on ? Theme.accentTint(0.85) : Theme.tint(swArea.containsMouse ? 0.22 : 0.16)
        Behavior on color { ColorAnimation { duration: Style.recolor } }
        border.width: Style.hairline; border.color: on ? Theme.accentTint(Style.rimLit) : Theme.tint(0.18)
        Accessible.role: Accessible.CheckBox
        Accessible.name: name
        Accessible.checkable: true
        Accessible.checked: on
        Accessible.onToggleAction: sw.flipped()
        Accessible.onPressAction: sw.flipped()
        Keys.onPressed: event => {
            if (event.key === Qt.Key_Space || event.key === Qt.Key_Return || event.key === Qt.Key_Enter) { if (!event.isAutoRepeat) sw.flipped(); event.accepted = true; }
        }
        Rectangle {
            width: sw.height - Style.space(4); height: width; radius: width / 2
            anchors.verticalCenter: parent.verticalCenter
            x: sw.on ? sw.width - width - Style.space(2) : Style.space(2)
            Behavior on x { enabled: !Style.reduceMotion; NumberAnimation { duration: Style.quick; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.easeOut } }
            color: sw.on ? Theme.surface : Theme.withAlpha(Theme.foreground, 0.85)
        }
        FocusRing {}
        MouseArea { id: swArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: sw.flipped() }
    }
    // A section's heading, its switch at the end of the line.
    component Heading: Item {
        id: head
        property string text: ""
        property bool on: false
        signal flipped()
        width: parent.width; height: Style.space(24)
        Label { anchors.verticalCenter: parent.verticalCenter; micro: true; text: head.text }
        RadioSwitch {
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            name: head.text; on: head.on
            onFlipped: head.flipped()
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
    Timer { id: settle; interval: 800; onTriggered: { net.refreshAll(); net.poll.refresh(); } }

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
                    accessibleName: Words.tr("Back to Quick settings"); raised: true
                    color: pressed ? Theme.tint(Style.fillPressed) : hovered ? Theme.tint(0.11) : Theme.tint(0.06)
                    onClicked: net.core.quick()
                    Icon { anchors.centerIn: parent; name: "chevron"; size: Style.iconSmall; rotation: 180 }
                }
                Label { anchors.verticalCenter: parent.verticalCenter; text: Words.tr("Connections"); font.pixelSize: Style.heading; font.weight: Font.DemiBold }
            }
            Row {
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                spacing: Style.space(6)
                Pressable {
                    visible: net.poll.link === "wifi"
                    width: qrLbl.implicitWidth + Style.space(16); height: Style.space(26); radius: height / 2
                    accessibleName: Words.tr("Share Wi-Fi QR code")
                    color: pressed ? Theme.tint(Style.fillPressed) : hovered ? Theme.accentTint(0.24) : Theme.accentTint(0.14)
                    onClicked: net.core.search("share wifi")
                    Label { id: qrLbl; anchors.centerIn: parent; text: Words.tr("Share Wi-Fi"); font.pixelSize: Style.caption; color: Theme.accent }
                }
                Pressable {
                    width: vpnLbl.implicitWidth + Style.space(16); height: Style.space(26); radius: height / 2
                    accessibleName: Words.tr("VPN settings")
                    color: net.poll.vpn !== "" ? Theme.accentTint(Style.fillTileOn) : pressed ? Theme.tint(Style.fillPressed) : hovered ? Theme.tint(Style.fillHover * 2) : Theme.tint(Style.fillTile)
                    onClicked: net.core.search("vpn")
                    Label { id: vpnLbl; anchors.centerIn: parent; text: net.poll.vpn !== "" ? net.poll.vpn : "VPN"; font.pixelSize: Style.caption
                        color: net.poll.vpn !== "" ? Theme.accent : Theme.withAlpha(Theme.foreground, Style.textDim) }
                }
            }
        }

        // Wi-Fi networks
        Column {
            visible: net.wifiRows.length > 0 || net.st.wifi === "on" || net.st.wifi === "off"
            width: parent.width; spacing: Style.space(4)
            Heading {
                visible: net.st.wifi === "on" || net.st.wifi === "off"
                text: Words.tr("Wi-Fi"); on: net.st.wifi === "on"
                onFlipped: net.flip("wifi", ["takumi", "switch", "wifi"])
            }
            Label { visible: !(net.st.wifi === "on" || net.st.wifi === "off"); micro: true; text: Words.tr("Wi-Fi") }
            Repeater {
                model: net.st.wifi === "off" ? [] : net.wifiRows
                delegate: Pressable {
                    id: wRow
                    required property var modelData
                    readonly property bool none: modelData.id === "wifi:none"   // no Wi-Fi card: a line of words, not a network
                    readonly property bool isOn: !none && String(modelData.subtitle ?? "").startsWith("Connected")   // words: reads the Palette row's English, not shown
                    width: parent.width; height: Style.rowHeight
                    radius: Style.rowRadius; raised: isOn
                    accessibleName: (modelData.title ?? "") + ". " + (modelData.subtitle ?? "")
                    color: isOn ? Theme.accentTint(Style.fillTileOn) : pressed ? Theme.tint(Style.fillPressed) : hovered ? Theme.tint(Style.fillTile + Style.fillHover) : Theme.tint(Style.fillTile)
                    onClicked: if (!wRow.none) net.core.search(wRow.isOn ? "share wifi" : (wRow.modelData.title ?? "wifi"))
                    Item {
                        id: sig; x: Style.space(12); anchors.verticalCenter: parent.verticalCenter
                        width: Style.iconSmall; height: Style.iconSmall
                        SignalIcon {
                            visible: !wRow.none
                            bars: wRow.modelData.bars ?? 3; size: Style.iconSmall
                            color: wRow.isOn ? Theme.accent : Theme.withAlpha(Theme.foreground, 0.78)
                        }
                        Icon { visible: wRow.none; name: "wired"; size: Style.iconSmall; color: Theme.withAlpha(Theme.foreground, 0.78) }
                    }
                    Column {
                        anchors { left: sig.right; leftMargin: Style.space(10); right: parent.right; rightMargin: Style.space(12); verticalCenter: parent.verticalCenter }
                        Label { width: parent.width; text: wRow.modelData.title ?? ""; font.weight: wRow.isOn ? Font.DemiBold : Font.Medium }
                        Label { width: parent.width; text: wRow.modelData.subtitle ?? ""; font.pixelSize: Style.caption; dim: Style.textDim }
                    }
                }
            }
        }

        // Bluetooth devices
        Column {
            visible: net.btRows.length > 0 || net.st.bt === "on" || net.st.bt === "off"
            width: parent.width; spacing: Style.space(4)
            Heading {
                visible: net.st.bt === "on" || net.st.bt === "off"
                text: Words.tr("Bluetooth"); on: net.st.bt === "on"
                onFlipped: net.flip("bt", ["takumi", "switch", "bluetooth"])
            }
            Label { visible: !(net.st.bt === "on" || net.st.bt === "off"); micro: true; text: Words.tr("Bluetooth") }
            Repeater {
                model: net.st.bt === "off" ? [] : net.btRows
                delegate: Pressable {
                    id: bRow
                    required property var modelData
                    readonly property bool isOn: String(modelData.subtitle ?? "").startsWith("Connected")   // words: reads the Palette row's English, not shown
                    width: parent.width; height: Style.rowHeight
                    radius: Style.rowRadius; raised: isOn
                    accessibleName: (modelData.title ?? "") + ". " + (modelData.subtitle ?? "")
                    color: isOn ? Theme.accentTint(Style.fillTileOn) : pressed ? Theme.tint(Style.fillPressed) : hovered ? Theme.tint(Style.fillTile + Style.fillHover) : Theme.tint(Style.fillTile)
                    onClicked: {
                        if (bRow.modelData.converse) net.core.search("bluetooth");
                        else if (bRow.modelData.run) { Quickshell.execDetached(bRow.modelData.run); settle.restart(); }
                    }
                    Icon {
                        id: bIc; x: Style.space(12); anchors.verticalCenter: parent.verticalCenter
                        name: bRow.modelData.glyph || "bt"; size: Style.iconSmall
                        color: bRow.isOn ? Theme.accent : Theme.withAlpha(Theme.foreground, 0.78)
                    }
                    Column {
                        anchors { left: bIc.right; leftMargin: Style.space(10); right: parent.right; rightMargin: Style.space(12); verticalCenter: parent.verticalCenter }
                        Label { width: parent.width; text: bRow.modelData.title ?? ""; font.weight: bRow.isOn ? Font.DemiBold : Font.Medium }
                        Label { width: parent.width; text: bRow.modelData.subtitle ?? ""; font.pixelSize: Style.caption; dim: Style.textDim }
                    }
                }
            }
        }
    }
}
