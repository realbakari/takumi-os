// One agent, in words: its name, the file it is in or what it runs, large; what that came to; the line it wrote last;
// what you asked for and how far its own steps are. In amber what waits on you or needs a look: a question, another agent
// in the same file, a setting of yours it changed. A press opens its pages. small: on a world further off, two lines.
import QtQuick
import "../Look"
import "../Parts"
import "../Shared"
import "Read.js" as Read

Pressable {
    id: card
    property var store: null
    property var agent: null                 // with know and shown, as Worlds hands it on
    property bool small: false
    property bool large: false
    property var home: null                  // a setting in your home it changed
    signal opened()
    readonly property var k: agent ? agent.know : null
    readonly property string shown: agent ? agent.shown : "rest"
    readonly property bool waits: shown === "waiting"
    readonly property var plan: agent && !store.past ? agent.plan : []
    readonly property string other: { if (!k || !store || shown === "ended") return ""; const s = Read.clash(store.records, agent.s, k.cur, store.t); const a = s === "" ? null : store.agent(s); return a ? a.name : ""; }
    keyboard: true
    radius: Style.rowRadius
    accessibleName: agent ? agent.name + ", " + headline() + ", " + under() : ""
    implicitHeight: words.implicitHeight + Style.stepItem * 2
    onClicked: opened()

    function headline() {
        if (!k) return "";
        if (shown === "stopped") return Words.tr("Stopped");
        if (shown === "running") return small ? Words.tr("Running") : Read.name(agent.dir) || agent.dir;
        if (waits) return k.ask ? (k.ask.tool === "Bash" ? Words.tr("Run {command}?", { command: k.ask.what }) : k.ask.what) : Words.tr("Waits for you");
        if (shown === "ended" || shown === "rest") return k.last === null ? Words.tr("Nothing yet") : Words.tr("Finished");
        if (k.doing === "run") return k.run.what;
        if (k.doing === "file") return Read.name(k.cur.rel);
        return k.cur ? Read.name(k.cur.rel) : Words.tr("Thinking");
    }
    function outcome(r) {
        if (r.state === "now") return Words.tr("running");
        if (r.failed && r.passed) return Words.tr("{failed} failed, {passed} passed", { failed: r.failed, passed: r.passed });
        if (r.failed) return Words.tr("{n} failed", { n: r.failed });
        if (r.passed) return Words.tr("{n} passed", { n: r.passed });
        if (r.state === "bad") return r.why || Words.tr("failed");
        return r.state === "left" ? Words.tr("it did not say") : Words.tr("done");
    }
    function under() {
        if (!k) return "";
        if (shown === "running") return store.resources(agent) || Words.tr("Running");
        if (waits) return Words.tr("It asks in its own window");
        const files = new Set(k.files.map(f => f.path)).size;
        if (shown === "ended" || shown === "rest") return files === 0 ? Words.tr("no files changed") : Words.n(files, "{n} file changed", "{n} files changed") + (k.run && k.run.state !== "now" ? ", " + outcome(k.run) : "");
        if (k.doing === "run") return outcome(k.run);
        if (!k.cur) return Words.tr("nothing changed yet");
        const where = Read.folder(k.cur.rel) || Words.tr("the top folder");
        if (k.cur.how === "gone") return Words.tr("deleted from {folder}", { folder: where });
        if (k.cur.add === null) return Words.tr("changed in {folder}", { folder: where });
        return Words.tr("+{add} −{gone} in {folder}", { add: k.cur.add, gone: k.cur.del, folder: where });
    }
    // The last line it wrote, as it writes it.
    readonly property string written: {
        if (small || !k || k.doing !== "file" || shown !== "working" || !k.cur.code) return "";
        const add = k.cur.code.filter(l => l[0] === "+" && l.trim().length > 3);
        return add.length ? add[add.length - 1].slice(1).trim() : "";
    }

    Column {
        id: words
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: Style.stepItem }
        spacing: Style.stepHair
        Label {
            width: parent.width; text: card.agent ? card.agent.name : ""
            font.pixelSize: card.large ? Style.body : Style.caption; dim: Style.textDim
            horizontalAlignment: card.small ? Text.AlignHCenter : Text.AlignLeft
        }
        Label {
            width: parent.width; text: card.headline()
            font.pixelSize: card.small ? Sizes.headlineFar : card.large ? Sizes.headlineWide : Sizes.headline
            font.weight: Font.DemiBold
            horizontalAlignment: card.small ? Text.AlignHCenter : Text.AlignLeft
            color: card.waits ? Theme.waitingText : card.shown === "failed" ? Theme.dangerText : Theme.foreground
        }
        Label {
            width: parent.width; text: card.under()
            wrapMode: card.waits ? Text.Wrap : Text.NoWrap; maximumLineCount: card.waits ? 2 : 1
            font.pixelSize: card.large ? Style.body : Style.caption; font.weight: Font.Normal
            horizontalAlignment: card.small ? Text.AlignHCenter : Text.AlignLeft
            color: card.shown === "failed" ? Theme.dangerText : Theme.tint(Style.textDim)
        }
        Label {
            visible: card.written !== ""
            width: parent.width; topPadding: Style.stepSnug
            tracked: false
            property real part: 1
            text: card.written.slice(0, Math.round(card.written.length * part))
            font.family: Style.monoFamily; font.pixelSize: card.large ? Style.caption : Style.micro; font.weight: Font.Normal
            color: Theme.accentText
            NumberAnimation on part { id: type; from: 0; to: 1; duration: Style.duration(Sizes.typing); running: false }
            Connections { target: card; function onWrittenChanged() { if (card.written !== "" && !card.store.past && card.store.clock - card.k.cur.t < 5) type.restart(); } }
        }
        Item { visible: act.visible; width: 1; height: Style.stepSnug }
        TextAct {
            id: act
            visible: card.waits && !card.store.past && !!card.agent.window
            anchors.horizontalCenter: card.small ? parent.horizontalCenter : undefined
            text: Words.tr("Go to it"); strong: true
            onClicked: card.store.goTo(card.agent)
        }
        Label {
            visible: !card.small && card.k !== null && card.k.goal !== ""
            width: parent.width; topPadding: Style.stepSnug
            text: card.k ? card.k.goal : ""
            wrapMode: Text.Wrap; maximumLineCount: 2
            font.pixelSize: card.large ? Style.body : Style.caption; font.weight: Font.Normal; dim: Style.textDim
        }
        Row {
            id: steps
            visible: !card.small && card.plan.length > 0
            width: parent.width; topPadding: Style.stepSnug; bottomPadding: Style.stepTight
            spacing: Style.stepTight
            Accessible.role: Accessible.StaticText
            Accessible.name: Words.tr("Step {n} of {all}", { n: Math.min(card.plan.length, card.plan.filter(p => p.state === "completed").length + 1), all: card.plan.length })
            Repeater {
                model: card.plan
                delegate: Rectangle {
                    required property var modelData
                    width: Math.max(1, (steps.width - steps.spacing * (card.plan.length - 1)) / card.plan.length); height: Sizes.stepHigh; radius: height / 2
                    color: modelData.state === "completed" ? Theme.tint(0.7) : modelData.state === "in_progress" ? Theme.accent : Theme.tint(0.16)
                }
            }
        }
        Label {
            visible: !card.small && card.other !== ""
            width: parent.width; topPadding: Style.stepTight
            text: Words.tr("{name} changed this file too", { name: card.other })
            wrapMode: Text.Wrap; maximumLineCount: 2
            font.pixelSize: Style.caption; color: Theme.waitingText
        }
        Row {
            visible: !card.small && card.home !== null && !card.store.past
            spacing: Style.stepTight
            Label { anchors.verticalCenter: parent.verticalCenter; text: card.home ? Words.tr("Changed {file}", { file: card.home.name }) : ""; font.pixelSize: Style.caption; color: Theme.waitingText }
            TextAct { visible: card.home !== null && card.home.back === true; anchors.verticalCenter: parent.verticalCenter; inset: Style.stepItem; text: Words.tr("Put it back"); enabled: card.store.busy === ""; onClicked: card.store.restore(card.home) }
        }
    }
}
