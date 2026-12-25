"""Stand-ins for Quickshell's modules, so Takumi's own QML loads where Quickshell does not run: the types it uses,
which start no program and read no file. The window tests (selection.py, notice.py, clock-window.py) and test/parts
put them beside a copy of the shell's folders. `python3 test/standins.py <folder>` writes them there."""
from pathlib import Path
import sys

MODULES = {
    "Singleton": "Item {}",
    "Scope": "Item {}",
    "Quickshell": """QtObject {
        property string shellDir
        property bool watchFiles
        function env(name) { return "" }
        // What a test sets: what a command says (answer), how long it takes, and the ones run and left (ran)
        property var answer: null
        property int wait: 0
        property var ran: []
        function execDetached(command) { ran = ran.concat([command]) }
        function hasThemeIcon(name) { return false }
        function iconPath(name, check) { return "" }
    }""",
    "DesktopEntries": """QtObject {
        property var applications: ({ values: [] })
        function byId(id) { return null }
        function heuristicLookup(name) { return null }
    }""",
    "SystemClock": """QtObject {
        enum Precision { Hours, Minutes, Seconds }
        property int precision
        property bool enabled: true
        property date date: new Date(2026, 5, 12, 10, 24)
    }""",
    # A list that keeps its rows: a thing with the same <objectProp> stays in the row it has.
    "ScriptModel": """ListModel {
        property var values: []
        property string objectProp
        function same(a, b) { return objectProp === "" ? a === b : a[objectProp] === b[objectProp] }
        onValuesChanged: {
            const want = values || []
            for (let i = 0; i < want.length; i++) {
                let at = i
                while (at < count && !same(get(at).modelData, want[i])) at++
                if (at === count) { insert(i, { modelData: want[i] }); continue }
                if (at !== i) move(at, i, 1)
                set(i, { modelData: want[i] })
            }
            if (count > want.length) remove(want.length, count - want.length)
        }
    }""",
    "Io/FileView": """QtObject {
        property string path
        property bool printErrors
        property bool watchChanges
        property bool blockLoading
        property bool blockWrites
        property bool preload
        signal saveFailed()
        signal fileChanged()
        signal loaded()
        signal loadFailed()
        function reload() {}
        function text() { return "" }
        function setText(text) {}
    }""",
    "Io/Process": """QtObject {
        id: process
        property bool running
        property bool stdinEnabled
        property var environment
        property var wrote: []              // what a test reads back of what was written to it
        function write(line) { wrote = wrote.concat([line]) }
        property var command
        property QtObject stdout
        property QtObject stderr
        signal started()
        signal exited(int code)
        property var asked
        onRunningChanged: if (running && Quickshell.answer) { asked = command; said.restart() }
        property Timer said: Timer {
            interval: Quickshell.wait
            onTriggered: {
                const words = Quickshell.answer(asked)
                if (typeof words !== "string") return
                process.running = false          // plain "running" is the timer's own
                for (const out of [stdout, stderr]) if (out && out.streamFinished) { out.text = out === stdout ? words : ""; out.streamFinished() }
                exited(0)
            }
        }
    }""",
    "Io/SplitParser": "QtObject { signal read(string line) }",
    "Io/StdioCollector": "QtObject { property string text; signal streamFinished() }",
    "Wayland/IdleMonitor": "QtObject { property bool enabled; property real timeout; property bool respectInhibitors; property bool isIdle }",
    "Widgets/ClippingRectangle": "Rectangle { id: surface; clip: true; readonly property Item contentItem: surface }",
    "Widgets/IconImage": "Item { property string source; property real implicitSize; property bool asynchronous }",
}


ONE = ("Quickshell", "DesktopEntries")      # singletons


def write(folder):
    for name, source in MODULES.items():
        path = Path(folder) / "Quickshell" / (name + ".qml")
        path.parent.mkdir(parents=True, exist_ok=True)
        single = name in ONE
        path.write_text(("pragma Singleton\n" if single else "") + "import QtQuick\n" + ("import Quickshell\n" if name == "Io/Process" else "") + source)
        with (path.parent / "qmldir").open("a") as types:
            types.write(("singleton " if single else "") + f"{path.stem} 1.0 {path.name}\n")


if __name__ == "__main__":
    write(sys.argv[1])
