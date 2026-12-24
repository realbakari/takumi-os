// Ask and agents: who helps you on this computer and what they did. The assistant in use, in a sentence; what it, Hands
// and your coding agents changed today, each with its Undo (takumi earlier horizon, the same list as on the Horizon);
// the coding agents, a press to open one in ~/Work or install it first (takumi agent open); and the ways in.
import QtQuick
import Quickshell
import Quickshell.Io
import "../Look"
import "../Look/Horizon.js" as Horizon
import "../Look/Undo.js" as Undo
import "../Parts"

FocusScope {
    id: cockpit
    required property var core
    property bool active: false
    property int most: Style.coreSurface   // the room it has on this screen (Core.qml)
    implicitWidth: Style.deckWidth
    implicitHeight: Math.min(most, column.implicitHeight + 2 * Style.stepBlock)

    property string engine: ""
    property string modelName: ""
    readonly property string helper: ({ "claude-code": "Claude", claude: "Claude", openai: "OpenAI", local: Words.tr("A model on this computer") })[engine]
        ?? (engine ? engine.charAt(0).toUpperCase() + engine.slice(1) : "")
    property var changes: []                // today's, newest first
    property bool changesRead: false
    readonly property int shown: 4
    property var agents: []                 // [{id, name, here}], from takumi agent open --list
    PanelRefresh { active: cockpit.active; onRequested: { cockpit.read(); if (!lister.running) lister.running = true; } }
    onActiveChanged: if (active) { cfg.reload(); Qt.callLater(() => { if (cockpit.active) cockpit.forceActiveFocus(); }); }

    function read() { if (!reader.running) reader.running = true; }
    Process {
        id: reader
        command: ["takumi", "earlier", "horizon"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { cockpit.changes = (JSON.parse(this.text).changes ?? []).slice().reverse(); cockpit.changesRead = true; } catch (e) {}
            }
        }
    }
    // One change is put back at a time; what is left to put back is read again after it.
    property string undoing: ""
    function undo(c) {
        if (undoer.running || c.state !== "left") return;
        undoing = Horizon.keyOf(c); undoer.what = Words.tr(c.title); undoer.command = c.run; undoer.running = true;
    }
    Process {
        id: undoer
        property string what: ""
        onExited: code => {
            cockpit.undoing = "";
            cockpit.read();
            if (code !== 0) cockpit.core.announce("warn", Words.tr("Not put back"), undoer.what, 6);
        }
    }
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

    Keys.onPressed: event => {
        if (scroll.key(event)) event.accepted = true;
        else if (event.key === Qt.Key_Escape || event.key === Qt.Key_Left || event.key === Qt.Key_Backspace) { core.quick(); event.accepted = true; }
        else if (event.text.length === 1 && event.text > " " && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))) {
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

            Column {
                width: parent.width; spacing: Style.stepTight
                DeckHead {
                    title: Words.tr("Ask and agents"); back: Words.tr("Back to Quick settings")
                    onReturned: cockpit.core.quick()
                    DeckButton {
                        text: cockpit.engine ? Words.tr("Change assistant") : Words.tr("Set up")
                        asks: !cockpit.engine                      // the accent only while setting up is what waits
                        onClicked: cockpit.core.search("assistant")
                    }
                }
                DeckLabel {
                    maximumLineCount: 2
                    text: cockpit.engine ? cockpit.helper + (cockpit.modelName ? " · " + cockpit.modelName : "") + ". " + Words.tr("It can only use Takumi’s own commands, and asks before a risky one.")
                                         : Words.tr("No assistant yet, so nothing leaves this computer.")
                }
            }

            Column {
                width: parent.width; spacing: Style.stepTight
                DeckLabel { micro: true; text: Words.tr("Changed for you today") }
                DeckLabel {
                    visible: cockpit.changesRead && cockpit.changes.length === 0
                    text: Words.tr("Nothing. What Ask, Hands or an agent changes shows here, with a way to put it back.")
                }
                DeckGroup {
                    Repeater {
                        model: cockpit.changes.slice(0, cockpit.shown)
                        delegate: Item {
                            id: change
                            required property var modelData
                            readonly property bool busy: cockpit.undoing === Horizon.keyOf(modelData)
                            readonly property string stays: modelData.state === "undone" ? "" : modelData.state !== "left" ? Undo.sentence(modelData.state, modelData.stays, Words.tr)
                                : modelData.stays ? Words.tr(modelData.stays) : ""
                            width: parent.width; height: Math.max(Style.rowHeight, about.implicitHeight + 2 * Style.stepTight)
                            Column {
                                id: about
                                anchors { left: parent.left; leftMargin: Style.stepGroup; right: end.left; rightMargin: Style.stepGroup; verticalCenter: parent.verticalCenter }
                                Label {
                                    width: parent.width; font.weight: Font.Medium
                                    dim: change.modelData.state === "undone" ? Style.textDim : 1
                                    text: Undo.brief(Words.tr(change.modelData.title)) + (change.modelData.more > 0 ? " " + Words.tr("and {n} more", { n: change.modelData.more }) : "")
                                }
                                Label {
                                    width: parent.width; font.pixelSize: Style.caption; dim: Style.textDim
                                    text: (change.modelData.who === "ask" ? Words.tr("Ask") : Horizon.who(change.modelData.who)) + ", " + Style.formatTime(new Date(change.modelData.t * 1000))
                                }
                                Label {     // what stays, or why there is no way back: whole, since it is read before the press
                                    visible: change.stays !== ""
                                    width: parent.width; font.pixelSize: Style.caption; dim: Style.textDim
                                    wrapMode: Text.WordWrap; elide: Text.ElideNone
                                    text: change.stays
                                }
                            }
                            Item {
                                id: end
                                anchors { right: parent.right; rightMargin: Style.stepGroup; verticalCenter: parent.verticalCenter }
                                width: put.visible ? put.width : word.visible ? word.implicitWidth : 0; height: Style.deckButton
                                DeckButton {
                                    id: put
                                    visible: change.modelData.state === "left"
                                    text: change.busy ? Words.tr("Putting it back…") : change.modelData.stays ? Words.tr("Undo in part") : Words.tr("Undo")
                                    accessibleName: put.text + " · " + Words.tr(change.modelData.title) + (change.stays ? " · " + change.stays : "")
                                    enabled: !change.busy
                                    onClicked: cockpit.undo(change.modelData)
                                }
                                Label {
                                    id: word
                                    visible: change.modelData.state === "undone"
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: Words.tr("Put back")
                                    font.pixelSize: Style.caption; dim: Style.textMicro; elide: Text.ElideNone
                                }
                            }
                        }
                    }
                    DeckRow {
                        visible: cockpit.changes.length > cockpit.shown
                        height: Style.rowHeightCompact
                        accessibleName: moreWords.text
                        onClicked: { Quickshell.execDetached(["takumi", "earlier", "open"]); cockpit.core.close(); }
                        Label { id: moreWords; x: Style.stepGroup; anchors.verticalCenter: parent.verticalCenter
                                text: Words.n(cockpit.changes.length - cockpit.shown, "{n} more, in Earlier", "{n} more, in Earlier"); font.pixelSize: Style.caption; dim: Style.textDim }
                    }
                }
            }

            // The coding agents: each one this computer has opens in a terminal in ~/Work; one it lacks says so and
            // installs on a press, after asking (takumi agent open, a conversation in the Core).
            Column {
                visible: cockpit.agents.length > 0
                width: parent.width; spacing: Style.stepTight
                DeckLabel { micro: true; text: Words.tr("Coding agents") }
                DeckGroup {
                    Repeater {
                        model: cockpit.agents
                        delegate: DeckRow {
                            id: agentRow
                            required property var modelData
                            height: Style.rowHeightCompact
                            accessibleName: modelData.here ? Words.tr("Open {name}", { name: modelData.name }) : Words.tr("Install {name}", { name: modelData.name })
                            onClicked: cockpit.core.converse({ id: "agent:open:" + modelData.id, title: modelData.here ? Words.tr("Open {name}", { name: modelData.name }) : Words.tr("Install {name}", { name: modelData.name }),
                                                               subtitle: modelData.here ? Words.tr("In a terminal, in ~/Work") : Words.tr("Then open it in ~/Work"),
                                                               icon: "term", kind: "Agent", converse: true, run: ["takumi", "agent", "open", modelData.id] })
                            Icon { id: agentIcon; x: Style.stepGroup; anchors.verticalCenter: parent.verticalCenter; name: "term"; size: Style.iconSmall
                                   color: Theme.withAlpha(Theme.foreground, agentRow.modelData.here ? 0.85 : Style.textFaint) }
                            Label {
                                anchors { left: agentIcon.right; leftMargin: Style.stepItem; right: agentState.left; rightMargin: Style.stepItem; verticalCenter: parent.verticalCenter }
                                text: agentRow.modelData.name
                                dim: agentRow.modelData.here ? 1 : Style.textDim
                            }
                            Label {
                                id: agentState
                                anchors { right: parent.right; rightMargin: Style.stepGroup; verticalCenter: parent.verticalCenter }
                                text: agentRow.modelData.here ? Words.tr("Open") : Words.tr("Install")
                                font.pixelSize: Style.caption; dim: Style.textDim; elide: Text.ElideNone
                            }
                        }
                    }
                }
            }

            // Two ways in: ask something here, or let an assistant you already use act on this computer (docs/intent.md, MCP).
            Row {   // halves, until a longer language needs more of one
                width: parent.width; spacing: Style.tileGap
                DeckButton { id: askButton; width: parent.width - parent.spacing - connectButton.width; height: Style.levelHeight; text: Words.tr("Ask something"); onClicked: cockpit.core.show() }
                DeckButton { id: connectButton; width: Math.min(parent.width - parent.spacing - askButton.implicitWidth, Math.max((parent.width - parent.spacing) / 2, implicitWidth)); height: Style.levelHeight; text: Words.tr("Connect another assistant"); onClicked: cockpit.core.search("mcp") }
            }
        }
    }
}
