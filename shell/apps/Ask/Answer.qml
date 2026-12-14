// The answer, paragraph by paragraph, each with the steps it rests on under it. The model ends a sentence that
// rests on what a step printed with that step's number, [2] (lib/intent.sh, intent_agent_prompt); here the
// numbers leave the words and become a line each: "from takumi wifi list · 12 s ago". A press shows what that
// step printed; a command that only reads (risk 0) can be run again, here, and its answer read fresh. A number
// that names no step that ran is dropped, never shown as a source. See docs/ask.md.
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
            width: answer.width
            spacing: Style.stepHair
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
            Repeater {
                model: answer.cites(para.modelData)
                delegate: Source {
                    required property int modelData
                    width: para.width
                    step: answer.steps.find(s => s.n === modelData) ?? ({})
                    store: answer.store
                }
            }
        }
    }

    component Source: Column {
        id: src
        property var step: ({})
        property AskState store: null
        property bool open: false
        property string fresh: ""        // what it printed when run again here
        property real freshAt: 0
        property real now: Date.now() / 1000
        readonly property real at: freshAt || Number(step.at || 0)
        // The source by its name, as the Palette says it ("Wi-Fi networks"); its exact line shows when it opens.
        readonly property string name: {
            if (step.title) return Words.tr(step.title);
            const w = step.summary || (store && store.manifest ? store.words(step.line ?? "") : "");
            return w ? Words.tr(w).split(/:\s+|：/)[0] : String(step.line ?? "").replace(/^takumi\s+/, "");
        }
        readonly property int risk: step.risk !== undefined ? step.risk : (store ? store.risk(step.line ?? "") : 1)
        readonly property string age: {
            if (!at) return "";
            const s = Math.max(0, Math.round(now - at));
            return s < 60 ? Words.tr("{n} s ago", { n: s }) : s < 3600 ? Words.tr("{n} min ago", { n: Math.floor(s / 60) })
                : s < 86400 ? Words.tr("{n} h ago", { n: Math.floor(s / 3600) }) : Words.tr("{n} d ago", { n: Math.floor(s / 86400) });
        }
        spacing: Style.stepHair
        Timer { interval: 1000; repeat: true; running: src.visible && src.at > 0; onTriggered: src.now = Date.now() / 1000 }
        Row {
            spacing: Style.stepTight
            Pressable {
                id: from
                height: Math.max(Style.space(22), fromRow.implicitHeight + Style.stepHair * 2)
                width: fromRow.implicitWidth + Style.stepSnug * 2
                radius: Style.slotRadius
                raised: true
                activeFocusOnTab: true
                accessibleName: Words.tr("Source: {name}", { name: src.name }) + ", " + (src.step.line ?? "")
                onClicked: src.open = !src.open
                Keys.onSpacePressed: src.open = !src.open
                FocusRing {}
                Row {
                    id: fromRow
                    anchors.verticalCenter: parent.verticalCenter
                    x: Style.stepSnug
                    spacing: Style.stepTight
                    Icon { anchors.verticalCenter: parent.verticalCenter; name: "cmd"; size: Style.iconSmall; color: Theme.withAlpha(Theme.foreground, Style.textDim) }
                    Label { id: fromWords; anchors.verticalCenter: parent.verticalCenter; text: src.name; font.pixelSize: Style.caption; dim: Style.textDim }
                    Label { anchors.verticalCenter: parent.verticalCenter; visible: src.age !== ""; text: "· " + src.age; font.pixelSize: Style.caption; font.features: { "tnum": 1 }; dim: Style.textFaint }
                }
            }
            AppAction {
                visible: src.risk === 0 && (src.step.line ?? "").startsWith("takumi ")
                flat: true
                enabled: !again.running
                height: from.height
                width: againWords.implicitWidth + Style.stepItem * 2
                accessibleName: againWords.text
                onClicked: { src.open = true; again.running = true; }
                Label { id: againWords; anchors.centerIn: parent; text: again.running ? Words.tr("Running…") : Words.tr("Run again"); font.pixelSize: Style.caption; color: parent.ink }
            }
        }
        Label {
            visible: src.open
            x: Style.stepSnug
            width: src.width - Style.stepSnug
            text: src.step.line ?? ""
            font.family: Style.monoFamily
            font.pixelSize: Style.caption
            wrapMode: Text.WrapAnywhere
            elide: Text.ElideNone
        }
        Label {
            visible: src.open
            x: Style.stepSnug
            width: src.width - Style.stepSnug
            // A conversation read back from the transcript kept what ran, not what it printed.
            text: src.fresh ? src.fresh.trim() || Words.tr("It printed nothing")
                : src.step.out === undefined ? Words.tr("What it printed was not kept: run it again to see")
                : String(src.step.out).trim() || Words.tr("It printed nothing")
            font.family: Style.monoFamily
            font.pixelSize: Style.caption
            dim: Style.textDim
            wrapMode: Text.WrapAnywhere
            elide: Text.ElideNone
            maximumLineCount: 12
        }
        // Run again: the same takumi line, its words as they were (the step's line, split on its spaces, quotes
        // honoured), in a process of its own; only a command that reads (risk 0) is offered.
        Process {
            id: again
            command: ["takumi"].concat(src.words(src.step.line ?? ""))
            stdout: StdioCollector { onStreamFinished: { src.fresh = text.slice(0, 4000); src.freshAt = Date.now() / 1000; } }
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
}
