//@ pragma NativeTextRendering
// Focus: one press sets up a work session (do not disturb on, the time left in the Core at rest, a kind's apps and
// look) and it ends with a line on what you got done, kept in ~/.local/state/takumi/focus.tsv with your week. A
// window of its own (qs -p, started by takumi focus open), never part of the shell: it imports the shell's look and
// parts, not its Core or Sky. The commands (lib/focus.sh) do the work; this shows and asks. See docs/focus.md.
//
//   qs -p <this file> ipc call focus front   the open window reads the session again and comes forward
import QtQuick
import Quickshell
import Quickshell.Io
import "Look"
import "Parts"
import "Shared"
import "Focus"

ShellRoot {
    id: root

    FocusModel { id: focusModel }

    // Not "show": qs keeps that word for itself.
    IpcHandler {
        target: "focus"
        function front(): void {
            win.visible = true;
            focusModel.readState();
        }
    }

    AppWindow {
        id: win
        // The Core names a window by its title, matched to its entry's Name (takumi-focus.desktop).
        title: "Focus"  // words: the window's title is its desktop entry's Name, so the Core names it
        preferredWidth: Sizes.windowWidth
        preferredHeight: Sizes.windowHeight
        // The smallest that keeps the lengths on one line and Start, its words and the week in sight; more scrolls.
        minimumSize: Qt.size(Style.space(400), Style.space(520))
        color: Theme.background
        sentence: focusModel.sentence()
        // Closing the window ends Focus's window only; a session goes on, its time in the Core.
        onVisibleChanged: if (!visible) Qt.quit()

        FocusPage {
            anchors.fill: parent
            store: focusModel
        }
    }
}
