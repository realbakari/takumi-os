// The answer, paragraph by paragraph, each with the steps it rests on under it. The model ends a sentence that
// rests on what a step printed with that step's number, [2] (lib/intent.sh, intent_agent_prompt); here the
// numbers leave the words and become small chips on one line under the paragraph: the command's name and how long
// ago it ran, "Wi-Fi status · 12 s ago". A press opens one under them, framed: its exact line, what it printed and,
// for a command that only reads (risk 0), Run again, here, its answer read fresh. A number that names no step that
// ran is dropped, never shown as a source. See docs/intent.md.
import QtQuick
import Quickshell.Io
import "../Look"
import "../Parts"

Column {
    id: answer
    property string text: ""
    property var steps: []           // [{n, line, out, at, risk, state}]: the steps of this conversation
    property AskState store: null    // for a step read back from the transcript: its risk, from the manifest
    property color ink: Theme.foreground
    spacing: Style.stepGroup
    // The words alone, the numbers taken out: what Copy copies.
    readonly property string plain: text.split("\n").map(p => answer.clean(p)).join("\n")
    function clean(p) { return p.replace(/\s*(\[\d+\])+/g, "").replace(/ +([.,;:!?])/g, "$1"); }
    function cites(p) {
        const seen = [];
        const re = /\[(\d+)\]/g;
        let m;
        while ((m = re.exec(p)) !== null) {
            const n = Number(m[1]);
            if (!seen.includes(n) && answer.steps.some(s => s.n === n && (s.state === "done" || s.state === "failed"))) seen.push(n);
        }
        return seen;
    }

    Repeater {
        model: answer.text.split(/\n\s*\n|\n/).filter(p => p.trim() !== "")
        delegate: Column {
            id: para
            required property string modelData
            readonly property var cited: answer.cites(modelData)
            property int openN: -1          // the source opened under this paragraph, by its step number
            width: answer.width
            spacing: Style.stepSnug
            Label {
                width: para.width
                text: answer.clean(para.modelData)
                color: answer.ink
                font.pixelSize: Style.subtitle
                font.weight: Font.Normal
                lineHeight: 1.36
                wrapMode: Text.Wrap
                elide: Text.ElideNone
            }
            Flow {
                width: para.width
                visible: para.cited.length > 0
                spacing: Style.stepSnug
                Repeater {
                    model: para.cited
                    delegate: SourceChip {
                        required property int modelData
                        step: answer.steps.find(s => s.n === modelData) ?? ({})
                        store: answer.store
                        open: para.openN === modelData
                        onToggled: para.openN = open ? -1 : modelData
                    }
                }
            }
            SourcePanel {
                width: para.width
                visible: para.openN >= 0
                step: para.openN >= 0 ? (answer.steps.find(s => s.n === para.openN) ?? ({})) : ({})
                store: answer.store
            }
        }
    }

    // The name a source goes by, as the Palette says it, and how long ago it ran.
    function nameOf(step) {
        if (step.title) return Words.tr(step.title);
        const w = step.summary || (store && store.manifest ? store.words(step.line ?? "") : "");
        return w ? Words.tr(w).split(/:\s+|：/)[0] : String(step.line ?? "").replace(/^takumi\s+/, "");
    }
    function ageOf(at, now) {
        if (!at) return "";
        // Rounded as said aloud, and never "60 min": past 59 and a half minutes it is "1 h".
        const s = Math.max(0, Math.round(now - at)), m = Math.round(s / 60), h = Math.round(s / 3600);
        return s < 60 ? Words.tr("{n} s ago", { n: s }) : m < 60 ? Words.tr("{n} min ago", { n: m })
            : h < 24 ? Words.tr("{n} h ago", { n: h }) : Words.tr("{n} d ago", { n: Math.round(s / 86400) });
    }

    component SourceChip: Pressable {
        id: chip
        property var step: ({})
        property AskState store: null
        property bool open: false
        property real now: Date.now() / 1000
        signal toggled()
        readonly property string name: answer.nameOf(step)
        readonly property string age: answer.ageOf(Number(step.at || 0), now)
        // A claim that rests on a step that failed is not sourced: its chip says so, in red words.
        readonly property bool failed: step.state === "failed"
        height: Math.max(Style.space(24), chipRow.implicitHeight + Style.stepHair * 2)
        width: chipRow.implicitWidth + Style.stepItem * 2
        radius: Style.slotRadius
        raised: true
        selected: open
        activeFocusOnTab: true
        accessibleName: Words.tr("Source: {name}", { name: name }) + (failed ? ", " + Words.tr("did not work") : age ? ", " + age : "")
        Accessible.checkable: true
        Accessible.checked: open
        onClicked: chip.toggled()
        Keys.onSpacePressed: chip.toggled()
        FocusRing {}
        Timer { interval: 30000; repeat: true; running: chip.visible && Number(chip.step.at || 0) > 0; onTriggered: chip.now = Date.now() / 1000 }
        Row {
            id: chipRow
            anchors.centerIn: parent
            spacing: Style.stepTight
            Label {
                anchors.verticalCenter: parent.verticalCenter
                text: chip.name
                font.pixelSize: Style.caption
                color: chip.failed ? Theme.dangerText : Theme.foreground
                dim: chip.failed || chip.open || chip.hovered ? 1 : Style.textDim
            }
            Label {
                anchors.verticalCenter: parent.verticalCenter
                visible: text !== ""
                text: chip.failed ? "· " + Words.tr("did not work") : chip.age !== "" ? "· " + chip.age : ""
                font.pixelSize: Style.caption
                font.features: { "tnum": 1 }
                color: chip.failed ? Theme.dangerText : Theme.foreground
                dim: chip.failed ? 1 : Style.textDim
            }
        }
    }

    // What an opened source says, framed under its chips: the exact line in mono, what it printed, and Run again.
    component SourcePanel: Rectangle {
        id: panel
        property var step: ({})
        property AskState store: null
        property string fresh: ""        // what it printed when run again here
        property real freshAt: 0
        property int freshCode: 0
        readonly property bool failed: step.state === "failed"
        readonly property int risk: step.risk !== undefined ? step.risk : (store ? store.risk(step.line ?? "") : 1)
        readonly property bool kept: freshAt > 0 || step.out !== undefined
        onStepChanged: { fresh = ""; freshAt = 0; freshCode = 0; }
        height: inside.implicitHeight + Style.stepGroup * 2
        radius: Style.rowRadius
        color: Theme.tint(Style.fillHover)
        border.width: Style.hairline
        border.color: Theme.tint(Style.lineHair)
        Column {
            id: inside
            x: Style.stepGroup; y: Style.stepGroup
            width: panel.width - Style.stepGroup * 2
            spacing: Style.stepItem
            Item {
                width: inside.width
                height: Math.max(lineWords.implicitHeight, againButton.visible ? againButton.height : 0)
                Label {
                    id: lineWords
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - (againButton.visible ? againButton.width + Style.stepItem : 0)
                    text: panel.step.line ?? ""
                    font.family: Style.monoFamily
                    font.pixelSize: Style.caption
                    wrapMode: Text.Wrap
                    elide: Text.ElideNone
                }
                AskButton {
                    id: againButton
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    visible: panel.risk === 0 && (panel.step.line ?? "").startsWith("takumi ")
                    enabled: !again.running
                    text: again.running ? Words.tr("Running…") : Words.tr("Run again")
                    onClicked: again.running = true
                }
            }
            // A step that failed says how, in red, before anything it printed: "Exited 3 · printed nothing".
            Label {
                width: inside.width
                visible: panel.failed && panel.freshAt === 0
                readonly property bool silent: panel.step.out !== undefined && String(panel.step.out).trim() === ""
                text: Words.tr("Exited {n}", { n: panel.step.status ?? 1 }) + (silent ? " · " + Words.tr("printed nothing") : "")
                font.pixelSize: Style.caption
                font.features: { "tnum": 1 }
                color: Theme.dangerText
                wrapMode: Text.Wrap
                elide: Text.ElideNone
            }
            // Run again, once it came back: when, and how it went.
            Label {
                width: inside.width
                visible: panel.freshAt > 0
                text: Words.tr("Ran again at {time}", { time: Style.formatTime(new Date(panel.freshAt * 1000)) }) + " · "
                    + (panel.freshCode === 0 ? Words.tr("worked") : Words.tr("exited {n}", { n: panel.freshCode }))
                font.pixelSize: Style.caption
                font.features: { "tnum": 1 }
                color: panel.freshCode === 0 ? Theme.foreground : Theme.dangerText
                dim: panel.freshCode === 0 ? Style.textDim : 1
                wrapMode: Text.Wrap
                elide: Text.ElideNone
            }
            Label {
                width: inside.width
                visible: !(panel.failed && panel.freshAt === 0 && panel.step.out !== undefined && String(panel.step.out).trim() === "")
                // A conversation read back from the transcript kept what ran, not what it printed: said in words.
                text: panel.freshAt > 0 ? panel.fresh.trim() || Words.tr("It printed nothing")
                    : panel.step.out === undefined ? Words.tr("What it printed was not kept: run it again to see")
                    : String(panel.step.out).trim() || Words.tr("It printed nothing")
                font.family: panel.kept && text.length ? Style.monoFamily : Style.uiFamily
                font.pixelSize: Style.caption
                dim: Style.textDim
                wrapMode: Text.Wrap
                elide: Text.ElideNone
                maximumLineCount: 12
            }
        }
        // Run again: the same takumi line, its words as they were (split on its spaces, quotes honoured), in a
        // process of its own; only a command that reads (risk 0) is offered.
        Process {
            id: again
            command: ["takumi"].concat(answer.words(panel.step.line ?? ""))
            stdout: StdioCollector { id: againOut }
            onExited: code => { panel.fresh = againOut.text.slice(0, 4000); panel.freshCode = code; panel.freshAt = Date.now() / 1000; }
        }
    }

    function words(line) {
        const out = []; let w = "", q = "", have = false;
        const s = line.replace(/^takumi\s+/, "");
        for (let i = 0; i < s.length; i++) {
            const c = s[i];
            if (q) { if (c === q) q = ""; else if (c === "\\" && q === '"' && i + 1 < s.length) w += s[++i]; else w += c; continue; }
            if (c === "'" || c === '"') { q = c; have = true; }
            else if (c === "\\" && i + 1 < s.length) { w += s[++i]; have = true; }
            else if (c === " ") { if (have) { out.push(w); w = ""; have = false; } }
            else { w += c; have = true; }
        }
        if (have) out.push(w);
        return out;
    }
}
