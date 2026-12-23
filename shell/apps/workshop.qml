//@ pragma NativeTextRendering
// The Workshop: every coding agent on this computer, live: the files it changes as lights on its project's world, the
// changes themselves on pages, and what it leaves outside. A window of its own (qs -p, started by takumi workshop open),
// never part of the shell: it imports the shell's look and parts, not its Core or Sky. See docs/workshop.md.
import QtQuick
import Quickshell
import Quickshell.Io
import "Look"
import "Parts"
import "Shared"
import "Workshop"

ShellRoot {
    WorkshopModel { id: workshopModel }

    // takumi workshop open, asked again while the window is open.
    IpcHandler {
        target: "workshop"
        function show(view: string): string { if (view !== "") page.view = view; return "ok"; }
    }

    AppWindow {
        id: win
        // The Core names a window by its title, matched to its entry's Name (takumi-workshop.desktop).
        title: "Workshop"  // words: the window's title is its desktop entry's Name, so the Core names it
        preferredWidth: Sizes.windowWidth
        preferredHeight: Sizes.windowHeight
        minimumSize: Qt.size(Sizes.least, Sizes.leastHeight)
        color: Theme.background
        onVisibleChanged: if (!visible) Qt.quit()
        sentence: page.said()
        sentenceFailed: workshopModel.failed || (workshopModel.said !== "" && workshopModel.saidBad)
        actions: page.barActions

        WorkshopPage {
            id: page
            anchors.fill: parent
            focus: true
            store: workshopModel
            Component.onCompleted: { const v = Quickshell.env("TAKUMI_WORKSHOP_VIEW") ?? ""; if (v !== "") view = v; }
        }
    }
}
