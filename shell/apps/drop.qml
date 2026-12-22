//@ pragma NativeTextRendering
// Drop: files handed to a phone, or taken from one, over the network you are both on. The window is the page
// this computer has open: the code that is its address, how long it stays open, what is offered, each file as
// it goes and each as it arrives. Files let go on the window are offered. Closing the window closes the page.
// A standalone Quickshell window (qs -p, started by takumi drop open). See docs/drop.md.
//
//   qs -p <this file> ipc call drop front   brings the window forward
import QtQuick
import Quickshell
import Quickshell.Io
import "Look"
import "Parts"
import "Shared"
import "Drop"

ShellRoot {
    id: root

    DropModel { id: handing }

    IpcHandler {
        target: "drop"
        function front(): void { win.visible = true; }
    }

    AppWindow {
        id: win
        title: "Drop"  // words: desktop entry Name, so the Core names it
        preferredWidth: Sizes.windowWidth
        preferredHeight: Sizes.windowHeight
        // The smallest that shows the whole code, the time left, the address and what a phone does; the rest scrolls.
        minimumSize: Qt.size(Style.space(360), Style.space(480))
        color: Theme.background
        // Closing the window ends Drop, and with it the page.
        onVisibleChanged: if (!visible) Qt.quit()
        sentence: page.said()

        FocusScope {
            id: ground
            anchors.fill: parent
            focus: true
            Keys.onPressed: event => {
                const ctrl = (event.modifiers & Qt.ControlModifier) !== 0;
                if (ctrl && (event.key === Qt.Key_W || event.key === Qt.Key_Q)) { Qt.quit(); event.accepted = true; }
            }
            DropPage {
                id: page
                anchors.fill: parent
                anchors.margins: Sizes.pad
                store: handing
            }
            // The page goes on into its margin, to the window's edge
            Fades { view: ground; above: page.contentY; below: page.contentHeight - page.height - page.contentY }
        }
    }
}
