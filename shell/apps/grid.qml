//@ pragma NativeTextRendering
// Grid: tables that work themselves out, kept as plain files in a folder that is yours. A window of its own (qs -p,
// started by takumi grid open), never part of the shell: it imports the shell's look and parts, not its Core or Sky.
// The engine (takumi grid serve) does the work; this shows what it says and sends what was typed. See docs/grid.md.
//
//   qs -p <this file> ipc call grid table <id>   the open window goes to that table
import QtQuick
import Quickshell
import Quickshell.Io
import "Look"
import "Parts"
import "Shared"
import "Grid"

ShellRoot {
    id: root

    GridModel {
        id: gridModel
        // What was typed is kept before the window goes; if it cannot be, the window comes back and says so.
        onReadyToQuit: Qt.quit()
    }

    IpcHandler {
        target: "grid"
        function table(id: string): void {
            win.visible = true;
            gridModel.list();
            page.reveal(id);
        }
    }

    AppWindow {
        id: win
        // The Core names a window by its title, matched to its entry's Name (takumi-grid.desktop).
        title: "Grid"  // words: the window's title is its desktop entry's Name, so the Core names it
        preferredWidth: Sizes.windowWidth
        preferredHeight: Sizes.windowHeight
        color: Theme.background
        decidesClose: true
        onClosing: event => { event.accepted = false; page.close(); }
        sentence: page.said()
        sentenceFailed: page.bad
        actions: page.barActions

        GridPage {
            id: page
            anchors.fill: parent
            focus: true
            store: gridModel
            Component.onCompleted: reveal(Quickshell.env("TAKUMI_GRID_TABLE") || "")
        }
    }
}
