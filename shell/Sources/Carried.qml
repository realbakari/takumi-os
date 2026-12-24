// The files you carry in the Core at rest: dropped on it here, dragged off somewhere else (Core/CarrySeg.qml). Only
// where they are: takumi files carry keeps the list, and every screen's Core reads it. See docs/files.md.
import QtQuick
import Quickshell
import Quickshell.Io
import "../Look"

QtObject {
    id: carried
    required property var core             // CoreState, for what is said once they are dropped
    property var files: []                 // [{ path, kind: "file" | "folder" }], the newest last
    function name(f) { return f.path.slice(f.path.lastIndexOf("/") + 1) || "/"; }
    function url(path) { return "file://" + path.split("/").map(encodeURIComponent).join("/"); }
    // The files among what a drag brings: addresses on this computer, once each.
    function paths(urls) {
        const out = [];
        for (const u of urls ?? []) {
            const s = String(u);
            if (!s.startsWith("file:///")) continue;
            let p = s.slice(7);
            try { p = decodeURIComponent(p); } catch (e) { continue; }
            if (p.length > 1) p = p.replace(/\/+$/, "");
            if (!out.includes(p)) out.push(p);
        }
        return out;
    }
    function take(paths) { if (paths.length) Quickshell.execDetached(["takumi", "files", "carry"].concat(paths)); }
    // Off at once here; the command's own list follows.
    function letGo(paths) {
        if (!paths.length) return;
        const all = files.every(f => paths.includes(f.path));
        files = files.filter(f => !paths.includes(f.path));
        Quickshell.execDetached(["takumi", "files", "carry", "--off"].concat(all ? [] : paths));
    }
    // A drag off the Core has ended. niri does not pass on whether a window took what was dropped, so this cannot be
    // known: they are let go of, and a notice offers to go on carrying them. Files says so itself when one arrives
    // (apps/Files/FilesModel.qml, letGo), and then there is nothing to add.
    property var dropped: []
    function ended(paths, sure) {
        if (sure) { letGo(paths); return; }
        dropped = paths;
        settle.restart();
    }
    property Timer settle: Timer {
        interval: 900
        onTriggered: {
            const left = carried.dropped.filter(p => carried.files.some(f => f.path === p));
            carried.dropped = [];
            if (!left.length) return;
            carried.letGo(left);
            carried.core.showFlash({ icon: "doc", title: Words.n(left.length, "{n} file let go", "{n} files let go"),
                                     actions: [{ id: "keep", text: Words.tr("Keep carrying"), run: ["takumi", "files", "carry"].concat(left) }] }, 6000);
        }
    }
    // Asked as the pointer comes to them: a file that has gone meanwhile is let go before it can be dragged.
    function look() { if (files.length && !looker.running) looker.running = true; }
    property Process looker: Process { command: ["takumi", "files", "carry"] }
    property FileView list: FileView {
        path: (Quickshell.env("XDG_RUNTIME_DIR") || (Quickshell.env("HOME") + "/.cache")) + "/takumi/carried.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: { try { const a = JSON.parse(text()); carried.files = Array.isArray(a) ? a : []; } catch (e) { carried.files = []; } }
        onLoadFailed: carried.files = []
    }
}
