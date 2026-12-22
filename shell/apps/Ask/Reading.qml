// A reading: what a step that looked at the computer's health said, drawn from the command itself rather than told
// in words. For a step that ran `takumi health [area…]`, Ask reads `takumi health --json <areas>` again (risk 0, it
// only reads /sys, /proc and Takumi's own files) and draws each area as the Computer Health window does: its name,
// its word, its sentence, its figures in tabular numbers with the unit dimmer than the value, and what can be done.
// It is read as the conversation shows, so it says "now": an answer from yesterday keeps its words, the reading
// beside it is today's. A verb is the person's own press, as in the Health window; one that is a conversation runs
// in Ask (acted). Only the colour of a status that waits on you (amber) or failed (red) is used. See docs/ask.md.
// A step that ran `takumi system` or `takumi system service <name>` is read the same way, through SystemReading.js:
// the kernel and the services, or one service with Restart, Stop and Start (docs/system.md).
import QtQuick
import Quickshell.Io
import "../Look"
import "../Parts"
import "SystemReading.js" as SystemReading

Column {
    id: reading
    objectName: "reading"
    property string line: ""                 // the step's takumi line: "takumi health battery storage"
    readonly property var system: SystemReading.command(line)   // its reader when it looked at the system, or null
    signal acted(var argv, string words)
    readonly property var areas: {
        const w = line.replace(/^takumi\s+health(\s+main)?\s*/, "").split(/\s+/).filter(x => /^[a-z]+$/.test(x));
        return w;
    }
    property var shown: []                   // the areas as health_json gave them
    property real readAt: 0
    visible: shown.length > 0
    spacing: Style.stepItem

    Process {
        id: reader
        running: reading.line.startsWith("takumi health") || reading.system !== null
        command: reading.system ?? ["takumi", "health", "--json"].concat(reading.areas)
        stdout: StdioCollector {
            onStreamFinished: {
                if (reading.system) {
                    reading.shown = SystemReading.areas(reading.line, text, (t, a) => Words.tr(t, a), (v, p) => Words.figure(v, p));
                    reading.readAt = Date.now() / 1000;
                    return;
                }
                try {
                    const v = JSON.parse(text);
                    // Areas it named, as they are; the whole computer, only what waits on you or failed (or, when
                    // all is well, the first two), so a broad question does not bury its answer under eight cards.
                    const all = (v.areas ?? []).filter(a => a.status !== "none" || (a.figures ?? []).length > 0);
                    const loud = all.filter(a => a.status === "waits" || a.status === "failed");
                    reading.shown = reading.areas.length ? all : (loud.length ? loud : all.slice(0, 2));
                    reading.readAt = Date.now() / 1000;
                } catch (e) { reading.shown = []; }
            }
        }
    }

    Repeater {
        model: reading.shown
        delegate: Rectangle {
            id: card
            required property var modelData
            readonly property color statusInk: modelData.status === "failed" ? Theme.dangerText
                : modelData.status === "waits" ? Theme.waitingText : Theme.foreground
            // Where its colour goes: on its name (a service that failed), or, for the whole system, on the line
            // that says what failed (alert), so the kernel's name never reads as the failure (SystemReading.js, loud).
            readonly property bool lineLoud: modelData.loud === "line"
            readonly property color nameInk: lineLoud ? Theme.foreground : statusInk
            width: reading.width
            height: body.implicitHeight + Style.stepGroup * 2
            radius: Style.fieldRadius
            color: Theme.tint(Style.fillTile)
            border.width: Style.hairline
            border.color: Theme.tint(Style.lineHair)
            Accessible.role: Accessible.Grouping
            Accessible.name: [modelData.title, modelData.word, modelData.line].filter(x => x).join(". ")

            Column {
                id: body
                x: Style.stepBlock; y: Style.stepGroup
                width: card.width - Style.stepBlock * 2
                spacing: Style.stepGroup

                // Its name and word: "Battery · 91%", and "now", since it was read as this showed.
                Item {
                    width: body.width
                    height: Math.max(Style.icon, title.implicitHeight)
                    Icon {
                        id: glyph
                        anchors.verticalCenter: parent.verticalCenter
                        name: card.modelData.glyph || "pulse"
                        opacity: GraphicsInfo.api !== GraphicsInfo.Software || Style.insideViewport(this) ? 1 : 0
                        size: Style.iconSmall
                        color: card.modelData.status === "ok" || card.modelData.status === "none"
                            || card.lineLoud ? Theme.withAlpha(Theme.foreground, Style.textDim) : card.statusInk
                    }
                    Label {
                        id: title
                        // On the step cards' column of words: their state sits in a wider slot than this glyph.
                        anchors { left: glyph.right; leftMargin: Style.stepSnug + Style.stepTight; verticalCenter: parent.verticalCenter }
                        width: Math.min(implicitWidth, parent.width - glyph.width - now.width - Style.stepRegion)
                        text: Words.tr(card.modelData.title ?? "") + (card.modelData.word ? " · " + card.modelData.word : "")
                        font.weight: Font.Medium
                        color: card.nameInk
                        elide: Text.ElideRight
                    }
                    Label {
                        id: now
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        text: Words.tr("now")
                        font.pixelSize: Style.caption
                        dim: Style.textFaint
                    }
                }
                // What failed, when it is said apart from the rest (the whole system): in red, on its own line.
                Label {
                    width: body.width
                    visible: text !== ""
                    text: card.modelData.alert ?? ""
                    color: card.statusInk
                    wrapMode: Text.Wrap
                    elide: Text.ElideNone
                }
                Label {
                    width: body.width
                    visible: text !== ""
                    text: card.modelData.line ?? ""
                    dim: Style.textDim
                    wrapMode: Text.Wrap
                    elide: Text.ElideNone
                }
                // The figures: a value, its unit dimmer, its label under it; as many to a line as fit.
                Flow {
                    width: body.width
                    visible: (card.modelData.figures ?? []).length > 0
                    spacing: Style.stepRegion
                    Repeater {
                        model: (card.modelData.figures ?? []).slice(0, 6)
                        delegate: Column {
                            required property var modelData
                            spacing: 0
                            Row {
                                spacing: Style.stepHair
                                Label {
                                    anchors.baseline: unit.baseline
                                    text: String(parent.parent.modelData.value ?? "")
                                    font.pixelSize: Style.title
                                    font.features: { "tnum": 1 }
                                }
                                Label {
                                    id: unit
                                    visible: text !== ""
                                    text: String(parent.parent.modelData.unit ?? "")
                                    font.pixelSize: Style.micro
                                    dim: Style.textDim
                                }
                            }
                            Label {
                                text: Words.tr(String(parent.modelData.label ?? ""))
                                font.pixelSize: Style.micro
                                dim: Style.textDim
                            }
                        }
                    }
                }
                // What can be done, from the area itself ("Stop charging at 80%"): the person's own press.
                Flow {
                    width: body.width
                    visible: (card.modelData.verbs ?? []).length > 0
                    spacing: Style.stepSnug
                    Repeater {
                        model: (card.modelData.verbs ?? []).slice(0, 3)
                        delegate: AskButton {
                            required property var modelData
                            icon: modelData.glyph || ""
                            text: Words.tr(modelData.text ?? "")
                            onClicked: if (Array.isArray(modelData.run) && modelData.run[0] === "takumi") reading.acted(modelData.run, text)
                        }
                    }
                }
            }
        }
    }
}
