// Keep as a routine: the steps of one conversation that worked, under a name, with a schedule. Each step can be
// left out, and a risk 0 one can ask before it runs every time; a risk 1 or 2 one always asks, and says why.
// Saving runs takumi routine keep; a name in use is said under the name, in red, as a field that was wrong is.
import QtQuick
import Quickshell.Io
import "../Look"
import "../Parts"
import "History.js" as History

Column {
    id: sheet
    property var run: ({})               // a conversation from History.js
    property AskState store: null             // AskState, for the steps' words and risk
    signal kept(string words)
    signal cancelled()
    spacing: Style.stepBlock

    property var include: []             // per kept line: true to keep it
    property var asks: []                // per kept line: true to ask before it runs every time
    property string schedule: "on demand"
    property string problem: ""
    readonly property var lines: run.kept ?? []
    function reset() {
        include = lines.map(() => true);
        asks = lines.map(l => (store ? store.risk(l) : 0) > 0);
        schedule = "on demand"; problem = "";
        nameField.text = History.name(run.request);
        nameField.forceActiveFocus();
        nameField.selectAll();
    }
    function save() {
        const name = nameField.text.trim();
        if (!name) { problem = Words.tr("A routine needs a name."); return; }
        const only = [], ask = [];
        for (let i = 0; i < lines.length; i++) {
            if (include[i]) only.push(i + 1);
            if (include[i] && asks[i]) ask.push(i + 1);
        }
        if (only.length === 0) { problem = Words.tr("Keep at least one step."); return; }
        problem = "";
        const argv = ["takumi", "routine", "keep", run.id, name, "--only", only.join(","), "--when", schedule];
        if (ask.length) argv.push("--ask", ask.join(","));
        keeper.command = argv;
        keeper.running = true;
    }

    Label { width: sheet.width; text: Words.tr("Keep as a routine"); font.pixelSize: Style.title; font.weight: Font.DemiBold; wrapMode: Text.WordWrap; elide: Text.ElideNone }

    Column {
        width: sheet.width
        spacing: Style.stepTight
        Label { text: Words.tr("Name"); micro: true }
        Rectangle {
            width: sheet.width; height: AskStyle.button + Style.stepItem
            radius: Style.rowRadius
            color: Theme.tint(Style.fillField)
            border.width: Style.hairline
            border.color: sheet.problem ? Theme.danger : nameField.activeFocus ? Theme.accentTint(Style.rimLit) : Theme.tint(Style.lineHair)
            TextInput {
                id: nameField
                anchors { left: parent.left; right: parent.right; leftMargin: Style.stepGroup; rightMargin: Style.stepGroup; verticalCenter: parent.verticalCenter }
                color: Theme.foreground
                font.family: Style.uiFamily
                font.pixelSize: Style.subtitle
                selectionColor: Theme.accentTint(Style.fillTileOn)
                selectedTextColor: Theme.foreground
                maximumLength: 60
                clip: true
                Accessible.role: Accessible.EditableText
                Accessible.name: Words.tr("The routine’s name")
                Keys.onReturnPressed: sheet.save()
                Keys.onEnterPressed: sheet.save()
                Keys.onEscapePressed: sheet.cancelled()
                onTextChanged: sheet.problem = ""
            }
        }
        Label {
            width: sheet.width
            visible: sheet.problem !== ""
            wrapMode: Text.WordWrap
            elide: Text.ElideNone
            text: sheet.problem
            color: Theme.danger
            font.pixelSize: Style.caption
        }
    }

    Column {
        width: sheet.width
        spacing: Style.stepTight
        Label { text: Words.tr("Steps"); micro: true }
        Repeater {
            model: sheet.lines
            delegate: Column {
                id: line
                required property string modelData
                required property int index
                readonly property int risk: sheet.store ? sheet.store.risk(modelData) : 0
                width: sheet.width
                CheckRow {
                    width: parent.width
                    text: (sheet.store ? sheet.store.words(line.modelData) : "") || line.modelData
                    detail: line.modelData
                    checked: sheet.include[line.index] ?? true
                    onToggled: { const n = sheet.include.slice(); n[line.index] = !n[line.index]; sheet.include = n; }
                }
                CheckRow {
                    x: Style.checkBox + Style.stepItem
                    width: parent.width - x
                    visible: sheet.include[line.index] ?? true
                    locked: line.risk > 0
                    text: line.risk > 0 ? Words.tr("Asks before it runs, every time") : Words.tr("Ask before it runs, every time")
                    detail: line.risk > 0 ? Words.tr("It changes the system, so it always asks.") : ""
                    checked: line.risk > 0 || (sheet.asks[line.index] ?? false)
                    onToggled: { const n = sheet.asks.slice(); n[line.index] = !n[line.index]; sheet.asks = n; }
                }
            }
        }
    }

    Column {
        width: sheet.width
        spacing: Style.stepTight
        Label { text: Words.tr("Runs"); micro: true }
        SchedulePicker { width: sheet.width; value: sheet.schedule; onPicked: v => sheet.schedule = v }
    }

    Row {
        anchors.right: parent.right
        spacing: Style.stepSnug
        AskButton { text: Words.tr("Cancel"); onClicked: sheet.cancelled() }
        AskButton { text: keeper.running ? Words.tr("Keeping…") : Words.tr("Keep routine"); primary: true; enabled: !keeper.running; onClicked: sheet.save() }
    }

    Process {
        id: keeper
        property string last: ""
        onRunningChanged: if (running) last = ""
        stdout: SplitParser { onRead: line => { if (line.trim()) keeper.last = line.trim(); } }
        stderr: SplitParser { onRead: line => { if (line.trim()) keeper.last = line.trim(); } }
        onExited: (exitCode, exitStatus) => {
            if (exitCode === 0) { sheet.kept(keeper.last); return; }
            sheet.problem = keeper.last || Words.tr("The routine was not kept.");
        }
    }
}
