// Intent Cockpit: which engine and model Intent uses, what it was recently asked and what it ran (from
// ~/.local/state/takumi/intent/transcript.jsonl), the coding agents (Claude Code, Codex, OpenCode) with a
// press to open each in ~/Work or install it first (takumi agent open), and the ways to set it up or ask it.
import QtQuick
import Quickshell
import Quickshell.Io
import "../Look"
import "../Parts"

FocusScope {
    id: cockpit
    required property var core
    property bool active: false
    implicitWidth: Style.cockpitWidth
    implicitHeight: Math.min(Style.coreSurface, column.implicitHeight + Style.space(32))

    property string engine: ""
    property string modelName: ""
    property var entries: []

    property var agents: []                 // [{id, name, here}], from takumi agent open --list
    onActiveChanged: if (active) { cfg.reload(); loadTranscript(); if (!lister.running) lister.running = true; Qt.callLater(() => cockpit.forceActiveFocus()); }
    Process {
        id: lister
        command: ["takumi", "agent", "open", "--list"]
        stdout: StdioCollector {
            onStreamFinished: {
                cockpit.agents = this.text.split("\n").filter(l => l.trim()).map(l => {
                    const f = l.split("\t");
                    return { id: f[0], name: f[1] || f[0], here: f[2] === "yes" };
                });
            }
        }
    }

    FileView {
        id: cfg
        path: Quickshell.env("HOME") + "/.config/takumi/intent.toml"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            const t = text();
            const e = t.match(/^engine\s*=\s*"([^"]*)"/m);
            const m = t.match(/^model\s*=\s*"([^"]*)"/m);
            cockpit.engine = e ? e[1] : "";
            cockpit.modelName = m ? m[1] : "";
        }
    }
    function loadTranscript() { if (!reader.running) reader.running = true; }
    Process {
        id: reader
        command: ["sh", "-c", 'f="$HOME/.local/state/takumi/intent/transcript.jsonl"; [ -f "$f" ] && tail -n 6 "$f" || true']
        stdout: StdioCollector {
            onStreamFinished: {
                const out = [];
                for (const line of this.text.split("\n")) {
                    if (!line.trim()) continue;
                    try { out.unshift(JSON.parse(line)); } catch (e) {}
                }
                cockpit.entries = out;
            }
        }
    }

    Keys.onPressed: event => {
        if (event.key === Qt.Key_Escape) { core.close(); event.accepted = true; }
        else if (event.text.length === 1 && event.text > " " && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))) {
            core.search(event.text); event.accepted = true;
        }
    }

    Column {
        id: column
        x: Style.space(18); y: Style.space(16)
        width: parent.width - Style.space(36)
        spacing: Style.space(14)

        Item {
            width: parent.width; height: Math.max(Style.space(38), headWords.implicitHeight)
            Column {
                id: headWords
                anchors { left: parent.left; right: cfgBtn.left; rightMargin: Style.space(10); verticalCenter: parent.verticalCenter }
                spacing: Style.space(2)
                Label { width: parent.width; text: Words.tr("Intent Cockpit"); font.pixelSize: Style.heading; font.weight: Font.DemiBold }
                Label {
                    width: parent.width
                    font.pixelSize: Style.caption; dim: Style.textDim
                    text: cockpit.engine
                        ? Words.tr("{engine} · Typed commands only", { engine: cockpit.engine.charAt(0).toUpperCase() + cockpit.engine.slice(1) + (cockpit.modelName ? " · " + cockpit.modelName : "") })
                        : Words.tr("Not configured · Nothing leaves this computer until you choose an engine")
                    wrapMode: Text.WordWrap
                }
            }
            Pressable {
                id: cfgBtn
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                width: cfgLbl.implicitWidth + Style.space(18); height: Style.space(28); radius: height / 2
                raised: true; accessibleName: Words.tr("Configure assistant engine")
                color: pressed ? Theme.tint(Style.fillPressed) : hovered ? Theme.tint(0.11) : Theme.tint(0.06)
                onClicked: cockpit.core.search("assistant")
                Label { id: cfgLbl; anchors.centerIn: parent; text: cockpit.engine ? Words.tr("Switch engine") : Words.tr("Set up"); font.pixelSize: Style.caption
                    color: cockpit.engine ? Theme.withAlpha(Theme.foreground, Style.textDim) : Theme.accent }   // the accent only while setting up is what waits
            }
        }

        // Audited transcript entries
        Column {
            width: parent.width; spacing: Style.space(6)
            Label { micro: true; text: Words.tr("Recent activity") }
            Label {
                visible: cockpit.entries.length === 0
                text: Words.tr("No Intent actions recorded yet. Press Super+Space and type a sentence.")
                font.pixelSize: Style.caption; dim: Style.textFaint
                wrapMode: Text.WordWrap; width: parent.width
            }
            Repeater {
                model: cockpit.entries
                delegate: Rectangle {
                    required property var modelData
                    width: parent.width; height: Style.rowHeight
                    radius: Style.rowRadius
                    color: Theme.tint(Style.fillTile)
                    Bevel { radius: parent.radius }
                    Icon { id: ic; x: Style.space(12); anchors.verticalCenter: parent.verticalCenter; name: "quote"; size: Style.iconSmall; color: Theme.withAlpha(Theme.foreground, Style.textDim) }
                    Column {
                        anchors { left: ic.right; leftMargin: Style.space(10); right: badge.left; rightMargin: Style.space(8); verticalCenter: parent.verticalCenter }
                        spacing: Style.space(2)
                        Label { width: parent.width; text: modelData.request || modelData.prompt || Words.tr("Action"); font.weight: Font.DemiBold }
                        Label {
                            width: parent.width; font.pixelSize: Style.caption; dim: Style.textDim; font.family: Style.monoFamily
                            text: Array.isArray(modelData.commands) ? modelData.commands.join(" · ") : (modelData.line || modelData.command || "")
                            visible: text !== ""
                        }
                    }
                    Label {
                        id: badge
                        anchors { right: parent.right; rightMargin: Style.space(12); verticalCenter: parent.verticalCenter }
                        micro: true
                        text: modelData.status || Words.tr("Done")
                        // Only a failure gets a colour: done and declined are history, in the small labels' ink.
                        color: modelData.status === "error" ? Theme.danger : Theme.withAlpha(Theme.foreground, Style.textMicro)
                    }
                }
            }
        }

        // The coding agents: each one this computer has opens in a terminal in ~/Work; one it lacks says so and
        // installs on a press, after asking (takumi agent open, a conversation in the Core).
        Column {
            visible: cockpit.agents.length > 0
            width: parent.width; spacing: Style.space(6)
            Label { micro: true; text: Words.tr("Coding agents") }
            Repeater {
                model: cockpit.agents
                delegate: Pressable {
                    id: agentRow
                    required property var modelData
                    width: parent.width; height: Style.rowHeight; radius: Style.rowRadius; raised: true
                    accessibleName: modelData.here ? Words.tr("Open {name}", { name: modelData.name }) : Words.tr("Install {name}", { name: modelData.name })
                    color: pressed ? Theme.tint(Style.fillPressed) : hovered ? Theme.tint(Style.fillTile + Style.fillHover) : Theme.tint(Style.fillTile)
                    onClicked: cockpit.core.converse({ id: "agent:open:" + modelData.id, title: modelData.here ? Words.tr("Open {name}", { name: modelData.name }) : Words.tr("Install {name}", { name: modelData.name }),
                                                       subtitle: modelData.here ? Words.tr("In a terminal, in ~/Work") : Words.tr("Then open it in ~/Work"),
                                                       icon: "term", kind: "Agent", converse: true, run: ["takumi", "agent", "open", modelData.id] })
                    Icon { id: agentIcon; x: Style.space(12); anchors.verticalCenter: parent.verticalCenter; name: "term"; size: Style.iconSmall
                           color: Theme.withAlpha(Theme.foreground, agentRow.modelData.here ? 0.85 : Style.textFaint) }
                    Label {
                        anchors { left: agentIcon.right; leftMargin: Style.space(10); right: agentState.left; rightMargin: Style.space(8); verticalCenter: parent.verticalCenter }
                        text: agentRow.modelData.name
                        dim: agentRow.modelData.here ? 1 : Style.textDim
                    }
                    Label {
                        id: agentState
                        anchors { right: parent.right; rightMargin: Style.space(12); verticalCenter: parent.verticalCenter }
                        text: agentRow.modelData.here ? Words.tr("Open") : Words.tr("Install")
                        font.pixelSize: Style.caption; dim: Style.textDim; elide: Text.ElideNone
                    }
                }
            }
        }

        Row {
            width: parent.width; spacing: Style.tileGap
            Repeater {
                model: [
                    { icon: "quote", label: Words.tr("Ask Intent"), action: "open" },
                    { icon: "shield", label: Words.tr("MCP server"), action: "mcp" },
                    { icon: "pulse", label: Words.tr("Doctor"), action: "doctor" }
                ]
                delegate: Pressable {
                    required property var modelData
                    width: (parent.width - Style.tileGap * 2) / 3; height: Style.space(42)
                    radius: Style.tileRadius; raised: true; accessibleName: modelData.label
                    color: pressed ? Theme.tint(Style.fillPressed) : hovered ? Theme.tint(Style.fillTile + Style.fillHover) : Theme.tint(Style.fillTile)
                    onClicked: {
                        if (modelData.action === "open") cockpit.core.show();
                        else cockpit.core.search(modelData.action);
                    }
                    Row {
                        anchors.centerIn: parent; spacing: Style.space(6)
                        // Ask Intent is the panel's one main action: its mark alone is in the accent.
                        Icon { anchors.verticalCenter: parent.verticalCenter; name: modelData.icon; size: Style.iconSmall
                               color: modelData.action === "open" ? Theme.accent : Theme.withAlpha(Theme.foreground, Style.textDim) }
                        // A longer word in another language shrinks to fit the tile rather than run past it.
                        Label { anchors.verticalCenter: parent.verticalCenter; text: modelData.label; font.pixelSize: Style.caption
                                width: Math.min(implicitWidth, parent.parent.width - Style.iconSmall - Style.space(24)); fontSizeMode: Text.HorizontalFit; minimumPixelSize: Style.micro }
                    }
                }
            }
        }
    }
}
