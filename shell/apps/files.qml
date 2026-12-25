//@ pragma NativeTextRendering
// Files: your folders, in a window of Takumi's own. One folder at a time, through two lenses (a ledger and a
// grid of what things look like), the places you go down the left, how full each disk is, and when everything
// here last changed along the foot. Every figure on it is something a takumi files command read; every act is a
// takumi files command, and nothing is deleted: it goes to the Trash, and Ctrl+Z takes it back.
// A standalone Quickshell window (qs -p, started by takumi files). See docs/files.md.
//
//   qs -p <this file> ipc call files go <folder> [name]   goes there, the name chosen, and comes forward
import QtQuick
import Quickshell
import Quickshell.Io
import "Look"
import "Parts"
import "Shared"
import "Files"

ShellRoot {
    id: root

    FilesModel { id: fileStore }
    property bool choosing: Quickshell.env("TAKUMI_FILES_PROFILE") === "1"

    // Closing the window never cuts a copy short: it goes on without the window, and says so, and how it ended. Opening
    // Files meanwhile brings this window back.
    function leave() {
        if (!fileStore.working) { Qt.quit(); return; }
        if (win.visible) { win.visible = false; return; }        // comes back here, by onVisibleChanged
        tell(Words.tr("Still at it"), Words.tr("What Files was doing goes on; it says when it is done"));
    }
    function tell(title, detail) { Quickshell.execDetached(["takumi", "notice", "folder", title, detail]); }
    Connections {
        target: fileStore
        function onWorkingChanged() { if (!fileStore.working && !win.visible) { root.tell("Files", fileStore.last ? fileStore.last.words : ""); Qt.quit(); } }  // words: the app's name
    }

    IpcHandler {
        target: "files"
        function go(folder: string, name: string): void { root.choosing = false; fileStore.go(folder, name); win.visible = true; }
        function reveal(folder: string, names: string, details: int): void {
            root.choosing = false;
            fileStore.reveal(folder, JSON.parse(names), details === 1);
            win.visible = true;
            page.refocus();
        }
        function profile(folder: string): void { fileStore.go(folder, ""); root.choosing = true; win.visible = true; }
    }

    AppWindow {
        id: win
        title: "Files"  // words: desktop entry Name, so the Core names it
        preferredWidth: Sizes.windowWidth
        preferredHeight: Sizes.windowHeight
        color: Theme.background
        onVisibleChanged: if (!visible) root.leave()
        heading: page.heading || Words.tr(title)
        sentence: page.sentence
        actions: page.barActions

        PhotoBar {
            id: photo
            visible: root.choosing
            width: parent.width
            model: fileStore
            onDismissed: { root.choosing = false; page.refocus(); }
        }
        FilesPage {
            id: page
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom; top: photo.visible ? photo.bottom : parent.top }
            Connections {
                target: fileStore
                function onChoosePhoto() { root.choosing = true; }
            }
            onClosing: root.leave()
            store: fileStore
            photoBar: photo
        }
    }
}
