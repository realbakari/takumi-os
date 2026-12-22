//@ pragma NativeTextRendering
// Notes: somewhere to write a thing down, kept as plain files in a folder that is yours. A window of its own
// (qs -p, started by takumi notes open), never part of the shell: it imports the shell's look and parts, not its
// Core or Sky. The commands (lib/notes.sh) do the work; this shows what they print and sends what was typed.
// See docs/notes.md.
//
//   qs -p <this file> ipc call notes note <id>   the open window reads its list again and goes to that note
import QtQuick
import Quickshell
import Quickshell.Io
import "Look"
import "Parts"
import "Shared"
import "Notes"

ShellRoot {
    id: root

    NotesModel {
        id: notesModel
        // What was typed is kept before the window goes; if it cannot be, the window comes back and says so.
        onLeaving: Qt.quit()
        onHeld: win.visible = true
    }

    // Not "show": qs keeps that word for itself. With no id the list is only read again.
    IpcHandler {
        target: "notes"
        function note(id: string): void {
            win.visible = true;
            notesModel.read();
            page.reveal(id);
        }
    }

    AppWindow {
        id: win
        // The Core names a window by its title, matched to its entry's Name (takumi-notes.desktop).
        title: "Notes"  // words: the window's title is its desktop entry's Name, so the Core names it
        preferredWidth: Sizes.windowWidth
        preferredHeight: Sizes.windowHeight
        color: Theme.background
        onVisibleChanged: if (!visible) page.close()
        sentence: page.said()
        actions: page.barActions

        NotesPage {
            id: page
            anchors.fill: parent
            store: notesModel
            // TAKUMI_NOTES_VIEW=read opens the note drawn as its Markdown, for reading
            Component.onCompleted: { drawn = Quickshell.env("TAKUMI_NOTES_VIEW") === "read"; reveal(Quickshell.env("TAKUMI_NOTES_NOTE") || ""); }
        }
    }
}
