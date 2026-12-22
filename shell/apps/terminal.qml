//@ pragma NativeTextRendering
// Terminal: Takumi's own, drawn by its native engine (native/terminal, the QML module Takumi.Terminal). One process
// holds every terminal window: takumi terminal open starts it, or asks the running one for another window
// (qs ipc, "terminal open <folder> <command as JSON>"). Each window is tabs of panes; each pane keeps a ledger of
// the commands its shell marked (default/shell/title.bash). See docs/terminal.md.
//
//   qs -p <this file> ipc call terminal open "" ""          a window in the folder of the terminal in front, or home
//   qs -p <this file> ipc call terminal open ~/Work '["htop"]'
import QtQuick
import QtQml
import Quickshell
import Quickshell.Io
import "Look"
import "Parts"
import "Shared"
import "Terminal"

ShellRoot {
    id: root

    // Each window's folder and command, as it was asked for; a window takes itself out when its last tab goes.
    ListModel { id: windows }
    property int opened: 0
    readonly property string dropTitle: "Drop-down"  // words: niri's rule floats the window of this name (defaults.kdl)
    property var lastActive: null

    function open(dir, run, drop) {
        // No folder named: the folder of the terminal in front, if it is one of these.
        if (!dir && lastActive && lastActive.active && lastActive.page.pane) dir = lastActive.page.pane.session.cwd;
        windows.append({ key: ++opened, dir: dir || "", run: JSON.stringify(run || []), drop: drop === true });
    }
    // The drop-down (takumi window drop): one window, put away and not closed, so what runs in it goes on.
    function dropWindow() {
        for (let i = 0; i < windows.count; i++) if (windows.get(i).drop) return each.objectAt(i);
        return null;
    }
    function drop(dir) { const w = dropWindow(); if (w) w.visible = true; else open(dir, [], true); }
    // A window's last tab went. Said here, not in the window: taking its line out destroys the window, and what it
    // had left to do with it, so the process stayed with no window at all.
    function gone(key) {
        for (let i = 0; i < windows.count; i++) if (windows.get(i).key === key) { windows.remove(i); break; }
        if (windows.count === 0) Qt.quit();
    }
    function parseRun(text) {
        if (!text) return [];
        try { const v = JSON.parse(text); return Array.isArray(v) ? v.map(String) : []; } catch (e) { return []; }
    }
    Component.onCompleted: open(Quickshell.env("TAKUMI_TERMINAL_DIR"), parseRun(Quickshell.env("TAKUMI_TERMINAL_RUN")),
        Quickshell.env("TAKUMI_TERMINAL_DROP") === "1")

    IpcHandler {
        target: "terminal"
        function open(dir: string, run: string): void { root.open(dir, root.parseRun(run)); }
        function drop(dir: string): void { root.drop(dir); }
        function away(): void { const w = root.dropWindow(); if (w) w.visible = false; }
    }

    Instantiator {
        id: each
        model: windows
        delegate: AppWindow {
            id: win
            required property int index
            required property int key
            required property string dir
            required property string run
            required property bool drop
            readonly property alias page: page
            title: drop ? root.dropTitle : "Terminal"  // words: the window's title is its desktop entry's Name, so the Core names it
            preferredWidth: Sizes.windowWidth
            preferredHeight: Sizes.windowHeight
            minimumSize: Qt.size(Style.space(360), Style.space(220))
            color: Theme.background
            decidesClose: true
            onActiveChanged: if (active) root.lastActive = win
            // The window's close asks first if something runs; hiding is AppWindow's own, so the window goes here.
            onClosing: event => {
                event.accepted = false;
                const busy = page.busyPane();
                if (busy) { page.show(busy.h); busy.h.current = busy.q; busy.q.askClose(); }
                else page.closeAll();
            }
            toolbar: Component { TermBar { terminal: page; menu: newMenu } }

            TerminalPage {
                id: page
                anchors.fill: parent
                windowActive: win.active
                Component.onCompleted: newTab(win.dir, root.parseRun(win.run))
                onEmpty: win.leave()
                onNewWindow: dir => root.open(dir, [])
                function closeAll() { for (const h of tabs.slice()) for (const q of panesOf(h.root)) q.leave(); }
            }
            NewMenu {
                id: newMenu
                property Item anchor: null
                z: 10
                x: anchor ? anchor.mapToItem(page, 0, 0).x : 0
                y: Style.stepTight
                onChosen: kind => {
                    open = false;
                    const dir = page.pane ? page.pane.session.cwd : "";
                    if (kind === "window") root.open(dir, []);
                    else page.newTab(kind === "tab" ? dir : "", [], kind === "tab" ? "" : kind);
                }
            }
            MouseArea { anchors.fill: parent; z: 9; visible: newMenu.open; onClicked: newMenu.open = false }
            function leave() { win.visible = false; Qt.callLater(root.gone, win.key); }
        }
    }
}
