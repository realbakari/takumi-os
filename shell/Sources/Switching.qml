// Switching windows with Super+Tab or Alt+Tab (docs/the-strip.md, "Switching windows"): which windows, which one is
// chosen, and when you let go. Core/Switcher.qml draws it and has the keyboard meanwhile.
// niri tells nobody that a key was let go, so the shell takes the keyboard at the first press: from then on Tab, the
// arrows and the letting go come here. A tap is over before anything is drawn.
import QtQuick
import Quickshell
import Quickshell.Io
import "../Look"
import "../Look/Recent.js" as Recent
import "../Look/Atlas.js" as Atlas

QtObject {
    id: sw
    required property var niri
    required property var core
    required property var approvals
    // The windows you minimised, by id (Rest.qml reads them): going to one brings it back.
    property var minimised: []

    property bool active: false          // from the first press until you let go
    property bool shown: false           // held long enough to be looking
    property string output: ""
    property int chosen: -1
    property bool oneApp: false          // only one app's windows: Super+`
    property string app: ""
    property var ids: []                 // as they stood at the first press: the row does not reorder under you
    readonly property var all: ids.map(id => niri.windows.find(w => w.id === id)).filter(w => !!w)
    // Typing finds one: only those it fits stay in the row (Core/Switcher.qml knows what is said of each).
    property string query: ""
    property var says: w => [w.title ?? ""]
    readonly property bool finding: query.trim() !== ""
    readonly property var fits: { const out = {}; if (finding) for (const w of all) out[w.id] = Atlas.hit(query, says(w)); return out; }
    readonly property var windows: finding ? all.filter(w => fits[w.id] > 0) : all
    property int from: -1                // the window you were in
    property bool leaving: false         // let go, and niri is on its way to the window
    // The window you are in, also while the Core has the keyboard and niri calls none of them focused.
    function here() { return leaving ? chosen : niri.workspaces.find(w => w.is_focused)?.active_window_id ?? -1; }

    function appOf(w) { return Faces.appOf(w?.app_id, w?.title); }
    function press(by, app) {
        if (active && !leaving) { step(by, app); show(); return; }
        const was = here(), all = Recent.order(niri.windows, was), inside = niri.windows.find(w => w.id === was);
        const mine = app && inside ? all.filter(w => appOf(w) === appOf(inside)) : all;
        if (!mine.length) return;
        ids = mine.map(w => w.id);
        from = was;
        oneApp = app;
        chosen = Recent.first(ids, from, by);
        // Something asks you and has the keyboard: a tap still goes to the last window, and there is nothing to hold.
        if (approvals.active) { if (chosen !== from) go(chosen); return; }
        gone.stop(); leaving = false;
        core.close();
        output = niri.focusedOutput;
        told = false; query = ""; lifted = false;
        active = true;
        holding.restart(); deaf.restart();
    }
    function step(by, app) {
        if (leaving) return;
        if (app && !oneApp) {
            query = "";
            const w = niri.windows.find(x => x.id === chosen);
            ids = windows.filter(x => appOf(x) === appOf(w)).map(x => x.id);
            oneApp = true;
        }
        chosen = Recent.step(windows.map(w => w.id), chosen, by);
        if (unsure.running) unsure.restart();
    }
    // What is typed: the best of what it finds is chosen, and with the words gone again the row is as it stood.
    function seek(words) {
        if (!active || leaving) return;
        query = words.replace(/^\s+/, "").slice(0, 60);
        chosen = finding ? Recent.best(windows.map(w => w.id), fits, from) : Recent.first(ids, from, 1);
        show();
        if (unsure.running) unsure.restart();
    }
    // The nth in the row, there at once.
    function nth(n) { const w = windows[n - 1]; if (active && !leaving && w) { chosen = w.id; commit(); } }

    // Super let go. With another key at the same moment it was not a hand: the keyboard's own layer (default/keyd) lifts
    // Super for a letter it gives Ctrl, and puts it back when the letter is let go. So it waits a moment to be sure.
    property bool lifted: false
    property Timer settle: Timer { interval: 20; onTriggered: { sw.lifted = false; sw.commit(); } }
    function letGo() { if (active && !leaving && !lifted) settle.restart(); }
    function keyDown(held) {
        if (held) lifted = false;
        else if (settle.running) lifted = true;
        settle.stop();
    }
    function keyUp() { if (lifted) settle.restart(); }
    function choose(id) { if (active && !leaving && ids.includes(id)) chosen = id; }
    function show() { if (active && !leaving && !shown) { shown = true; holding.stop(); } }
    function closeChosen() { if (active && chosen > 0) niri.action(["close-window", "--id", String(chosen)]); }
    function commit() {
        if (!active || leaving) return;
        if (chosen <= 0 || chosen === from) { end(); return; }
        go(chosen);
        // The keyboard stays here until niri is there, so that what you type next is not typed into the old window.
        shown = false; leaving = true;
        holding.stop(); deaf.stop(); unsure.stop(); gone.restart();
    }
    property Timer gone: Timer { interval: 60; onTriggered: sw.end() }
    function cancel() { if (!leaving) end(); }
    function end() {
        active = false; shown = false; leaving = false; query = ""; lifted = false;
        settle.stop(); gone.stop(); holding.stop(); deaf.stop(); unsure.stop();
    }
    function go(id) {
        if (minimised.includes(id)) Quickshell.execDetached(["takumi", "window", "act", "restore", String(id)]);
        else niri.focusWindow(id);
    }

    // The keyboard came. With nothing held any more it was a tap; where that cannot be known (told stays false) a hand
    // that is still there says so by its next key, and one that is gone is not waited for long.
    property bool told: false
    function grabbed() { deaf.stop(); if (active && !told) unsure.restart(); }
    property var ear: Loader {
        source: "HeldKeys.qml"
        onLoaded: item.listen()
    }
    property Connections heard: Connections {
        target: sw.ear.item
        function onEntered(held) {
            if (!sw.active || sw.told) return;
            sw.told = true; sw.unsure.stop(); sw.deaf.stop();
            if (!held) sw.commit();
        }
        function onReleased() { sw.letGo(); }
    }
    onActiveChanged: if (active && ear.item) ear.item.listen()   // the keyboard was plugged in later
    property Timer holding: Timer { interval: Style.switchDwell; onTriggered: sw.show() }
    property Timer deaf: Timer { interval: 400; onTriggered: sw.commit() }        // something else kept the keyboard
    property Timer unsure: Timer { interval: 2500; onTriggered: sw.commit() }

    // What happens to the windows meanwhile: one that closes gives its place to its neighbour, and going to another
    // window by any other way ends the choosing.
    property var stood: []
    onWindowsChanged: {
        const now = windows.map(w => w.id);
        if (active && !all.length) end();
        else if (active && !finding && chosen > 0 && !now.includes(chosen)) chosen = Recent.heir(stood, now, chosen);
        else if (active && finding && chosen > 0 && !now.includes(chosen)) chosen = Recent.best(now, fits, from);
        stood = now;
    }
    property Connections moved: Connections {
        target: sw.niri
        function onFocusedWindowIdChanged() {
            const id = sw.niri.focusedWindowId;
            if (sw.active && !sw.leaving && id > 0 && id !== sw.from) sw.end();
        }
    }

    // The keys write each press here, a line each with its time, as the Core's do (Companion.qml says why).
    readonly property string keyFile: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/takumi-switch-key"
    property Process keyMaker: Process {
        running: true
        command: ["sh", "-c", ': > "$1"', "sh", sw.keyFile]
        onExited: sw.keyWatch.path = sw.keyFile
    }
    property int keyLines: 0
    property FileView keyWatch: FileView {
        watchChanges: true
        blockLoading: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            const lines = text().split("\n").filter(l => l.trim() !== "");
            if (lines.length < sw.keyLines) sw.keyLines = 0;
            for (let i = sw.keyLines; i < lines.length; i++) {
                const p = Recent.press(lines[i], Date.now());
                if (p) sw.press(p.by, p.app);
            }
            sw.keyLines = lines.length;
            sw.keyTidy.restart();
        }
    }
    property Timer keyTidy: Timer {
        interval: 5000
        onTriggered: if (sw.keyLines > 0 && !sw.active) { sw.keyLines = 0; sw.keyEmptier.running = true; }
    }
    property Process keyEmptier: Process { command: ["sh", "-c", ': > "$1"', "sh", sw.keyFile] }
}
