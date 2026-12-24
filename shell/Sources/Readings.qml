// The readings you keep in the Core at rest (Core/ReadingSeg.qml): takumi core readings works each of them out, asked at
// the turn of the minute while any is kept, and not at all when none is. A city's clock is told from the Core's own, so
// the two turn together. See docs/shell.md, "Readings you keep".
import QtQuick
import Quickshell
import Quickshell.Io
import "../Look"

QtObject {
    id: readings
    property bool active: true
    readonly property var kept: Style.readings          // their keys, from shell.toml
    property var all: []                                 // as they were last worked out
    property real asked: 0                               // when that was, in ms
    // One let go is gone at once; one just kept comes with the answer.
    readonly property var list: kept.map(k => all.find(r => r.key === k)).filter(r => r)
    onKeptChanged: refresh()
    function refresh() {
        if (!kept.length) { all = []; return; }
        if (asker.running) { again = true; return; }
        asker.running = true;
    }
    // The pointer has come to one: its words are worked out anew when they are not of this moment.
    function look() { if (Date.now() - asked > 15000) refresh(); }
    property bool again: false
    property Process asker: Process {
        command: ["takumi", "core", "readings", "--json"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { const a = JSON.parse(this.text); if (Array.isArray(a)) { readings.all = a; readings.asked = Date.now(); } } catch (e) {}
            }
        }
        onExited: if (readings.again) { readings.again = false; readings.refresh(); }
    }
    property Timer turn: Timer {
        running: readings.active && readings.kept.length > 0
        interval: 60000 - Date.now() % 60000 + 40
        onTriggered: { readings.refresh(); interval = 60000 - Date.now() % 60000 + 40; restart(); }
    }
    // What an agent just said it has left is shown as it says it.
    property FileView limits: FileView {
        path: readings.kept.includes("claude") ? Quickshell.env("HOME") + "/.local/state/takumi/agents/limits/claude.json" : ""
        watchChanges: true
        printErrors: false
        onFileChanged: { reload(); readings.refresh(); }
    }
}
