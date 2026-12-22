"""Stand-ins for Quickshell's modules, so Takumi's own QML loads where Quickshell does not run: the types it uses,
which start no program and read no file. The window tests (selection.py, notice.py, clock-window.py) and test/parts
put them beside a copy of the shell's folders. `python3 test/standins.py <folder>` writes them there."""
from pathlib import Path
import sys

MODULES = {
    "Singleton": "Item {}",
    "Quickshell": """QtObject {
        property string shellDir
        property bool watchFiles
        function env(name) { return "" }
        function execDetached(command) {}
        function hasThemeIcon(name) { return false }
        function iconPath(name, check) { return "" }
    }""",
    "DesktopEntries": """QtObject {
        property var applications: ({ values: [] })
        function byId(id) { return null }
        function heuristicLookup(name) { return null }
    }""",
    "Io/FileView": """QtObject {
        property string path
        property bool printErrors
        property bool watchChanges
        property bool blockLoading
        signal fileChanged()
        signal loaded()
        signal loadFailed()
        function reload() {}
        function text() { return "" }
    }""",
    "Io/Process": """QtObject {
        property bool running
        property bool stdinEnabled
        property var environment
        function write(line) {}
        property var command
        property QtObject stdout
        property QtObject stderr
        signal started()
        signal exited(int code)
    }""",
    "Io/SplitParser": "QtObject { signal read(string line) }",
    "Io/StdioCollector": "QtObject { property string text; signal streamFinished() }",
    "Widgets/ClippingRectangle": "Rectangle { clip: true }",
}


ONE = ("Quickshell", "DesktopEntries")      # singletons


def write(folder):
    for name, source in MODULES.items():
        path = Path(folder) / "Quickshell" / (name + ".qml")
        path.parent.mkdir(parents=True, exist_ok=True)
        single = name in ONE
        path.write_text(("pragma Singleton\n" if single else "") + "import QtQuick\n" + source)
        with (path.parent / "qmldir").open("a") as types:
            types.write(("singleton " if single else "") + f"{path.stem} 1.0 {path.name}\n")


if __name__ == "__main__":
    write(sys.argv[1])
