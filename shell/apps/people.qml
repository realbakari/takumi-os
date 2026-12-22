//@ pragma NativeTextRendering
// People: the people you keep, each with what you know of them, the time where they are and how far their
// birthday is, and vCard files in and out. A window of its own (qs -p, started by takumi people open), never part
// of the shell: it imports the shell's look and parts, not its Core or Sky. The commands (lib/people.sh) do the
// work; this shows and asks. See docs/people.md.
//
//   qs -p <this file> ipc call people person <id>   the open window reads its list again and shows that person
import QtQuick
import Quickshell
import Quickshell.Io
import "Look"
import "Parts"
import "Shared"
import "People"

ShellRoot {
    id: root

    PeopleModel { id: peopleModel }

    // Not "show": qs keeps that word for itself. With no id the list is only read again.
    IpcHandler {
        target: "people"
        function person(id: string): void {
            win.visible = true;
            peopleModel.read();
            page.reveal(id);
        }
    }

    AppWindow {
        id: win
        // The Core names a window by its title, matched to its entry's Name (takumi-people.desktop).
        title: "People"  // words: the window's title is its desktop entry's Name, so the Core names it
        preferredWidth: Sizes.windowWidth
        preferredHeight: Sizes.windowHeight
        color: Theme.background
        onVisibleChanged: if (!visible) Qt.quit()
        sentence: page.panes ? page.said() : ""
        actions: page.barActions

        PeoplePage {
            id: page
            anchors.fill: parent
            store: peopleModel
            Component.onCompleted: { mapped = Quickshell.env("TAKUMI_PEOPLE_VIEW") === "where"; opened = mapped; reveal(Quickshell.env("TAKUMI_PEOPLE_PERSON") || ""); }
        }
    }
}
