//@ pragma NativeTextRendering
// Quick preview for other apps (default/files/previewer.py, which owns GNOME's previewer name): the file the app
// asked about, in the same Peek as Space in Takumi's Files, read by takumi files peek. The previewer writes the
// path to show into TAKUMI_PEEK_SHOW, and the window follows it as the app's selection moves; an arrow is written
// to TAKUMI_PEEK_EVENTS for the app to move by. Space or Esc closes it. See docs/files.md.
import QtQuick
import Quickshell
import Quickshell.Io
import "Look"
import "Parts"
import "Shared"
import "Files"

ShellRoot {
    id: root
    FilesModel { id: store }
    property int sent: 0

    function show(path) {
        // The preview service writes the exact path, without a line ending.
        // A trailing space can distinguish it from another file next to it.
        if (path === "" || (store.peekData && store.peekData.path === path && !store.peekData.unreadable)) return;
        const name = path.replace(/\/+$/, "").replace(/^.*\//, "") || path;
        win.title = name;
        store.peekData = { path: path, kind: "", reading: true };
        reader.running = false;
        reader.command = ["takumi", "files", "peek", path];
        reader.running = true;
    }
    Process {
        id: reader
        stdout: StdioCollector {
            onStreamFinished: {
                let v = null;
                try { v = JSON.parse(text); } catch (e) {}
                if (v && store.peekData && v.path === store.peekData.path) store.peekData = v;
            }
        }
        onRunningChanged: {
            const d = store.peekData;
            if (!running && d && d.reading && command.length && d.path === command[command.length - 1])
                store.peekData = Object.assign({}, d, { reading: false, unreadable: true });
        }
    }
    FileView {
        path: Quickshell.env("TAKUMI_PEEK_SHOW")
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: root.show(text())
    }
    FileView {
        id: events
        path: Quickshell.env("TAKUMI_PEEK_EVENTS")
        preload: false
        blockWrites: true
        printErrors: false
    }

    AppWindow {
        id: win
        title: "Preview"
        preferredWidth: Style.space(560)
        preferredHeight: Style.space(640)
        minimumSize: Qt.size(Style.space(320), Style.space(300))
        color: Theme.background
        onVisibleChanged: if (!visible) Qt.quit()
        // The file's name and what it says of itself are the bar; Peek alone draws no second title.
        heading: store.peekData ? title : Words.tr(title)
        sentence: peek.said
        Peek {
            id: peek
            anchors.fill: parent
            store: store
            beside: false
            focus: true
            Keys.onPressed: e => {
                const arrow = { [Qt.Key_Up]: "up", [Qt.Key_Down]: "down", [Qt.Key_Left]: "left", [Qt.Key_Right]: "right" }[e.key];
                if (e.key === Qt.Key_Space || e.key === Qt.Key_Escape) { e.accepted = true; Qt.quit(); }
                else if (arrow) { e.accepted = true; root.sent += 1; events.setText(root.sent + " " + arrow + "\n"); }
            }
        }
    }
}
