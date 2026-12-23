//@ pragma NativeTextRendering
// Earlier: scrub back through your day and get things back. One timeline across what Takumi already keeps: the
// versions the hourly backups kept and the files changed since, what you copied, what apps said, the apps you used
// and the systems updates made. A window of its own (qs -p, started by takumi earlier open), never part of the
// shell: it imports the shell's look and parts, not its Core or Sky. The commands (lib/earlier.sh) do the work;
// this shows the day and asks them to act. See docs/earlier.md.
//
//   TAKUMI_EARLIER_AT       an epoch to open at (takumi earlier open "yesterday 3pm")
//   TAKUMI_EARLIER_FILTER   all, files or changes
//   qs -p <this file> ipc call earlier go <epoch> <filter>   the open window goes there and comes forward
import QtQuick
import Quickshell
import Quickshell.Io
import "Look"
import "Parts"
import "Shared"
import "Earlier"

ShellRoot {
    id: root

    EarlierModel { id: earlierModel }

    // Not "show": qs keeps that word for itself.
    IpcHandler {
        target: "earlier"
        function go(at: string, filter: string): void {
            win.visible = true;
            earlierModel.goTo(Number(at) || 0, ["files", "changes", "all"].includes(filter) ? filter : "");
        }
    }

    AppWindow {
        id: win
        title: "Earlier"  // words: desktop entry Name, so the Core names it
        preferredWidth: Style.space(900)
        preferredHeight: Style.space(640)
        // The smallest that keeps the kinds on one line and two moments in sight under both day buttons.
        minimumSize: Qt.size(Style.space(480), Style.space(480))
        color: Theme.background
        // Closing the window ends Earlier; nothing of it stays running.
        onVisibleChanged: if (!visible) Qt.quit()
        heading: page.heading || Words.tr(title)
        sentence: page.sentence

        EarlierPage {
            id: page
            anchors.fill: parent
            earlier: earlierModel
            onCloseRequested: Qt.quit()
        }
    }

    Component.onCompleted: {
        const at = Number(Quickshell.env("TAKUMI_EARLIER_AT") || 0);
        const filter = Quickshell.env("TAKUMI_EARLIER_FILTER") || "all";
        earlierModel.goTo(at, ["files", "changes"].includes(filter) ? filter : "");
        earlierModel.index();
        page.forceActiveFocus();
    }
}
