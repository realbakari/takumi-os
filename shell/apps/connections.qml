// Connections: where this computer is talking to right now, on a map, program by program, with what is
// listening and what has changed since the window opened. Every mark is a socket that is open; nothing is
// asked of anyone to draw it (lib/connections.sh). A standalone Quickshell window (qs -p, started by
// takumi connections open).
//
//   qs -p <this file> ipc call connections front   reads again and brings the window forward
import QtQuick
import Quickshell
import Quickshell.Io
import "Look"
import "Parts"
import "Shared"
import "Connections"

ShellRoot {
    id: root

    ConnectionsModel { id: links }

    IpcHandler {
        target: "connections"
        function front(): void {
            win.visible = true;
            links.read();
        }
    }

    FloatingWindow {
        id: win
        title: "Connections"  // words: desktop entry Name, so the Core names it
        implicitWidth: Sizes.windowWidth
        implicitHeight: Sizes.windowHeight
        color: Theme.background
        AppSurface {}
        onVisibleChanged: if (!visible) Qt.quit()

        ConnectionsPage {
            id: page
            anchors.fill: parent
            store: links
            onCloseRequested: Qt.quit()
        }
    }

    Component.onCompleted: page.forceActiveFocus()
}
