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

    AppWindow {
        id: win
        title: "Connections"  // words: desktop entry Name, so the Core names it
        preferredWidth: Sizes.windowWidth
        preferredHeight: Sizes.windowHeight
        color: Theme.background
        onVisibleChanged: if (!visible) Qt.quit()
        sentence: page.sentence
        // When the picture was read, and holding it still (Space does the same from the page)
        actions: Row {
            spacing: Style.stepGroup
            Text {
                anchors.baseline: holdWord.baseline
                visible: page.ready
                text: links.held ? Words.tr("held at {time}", { time: links.readAt }) : Words.tr("read {time}", { time: links.readAt })
                color: links.held ? Theme.waiting : Theme.withAlpha(Theme.foreground, Style.textMicro)
                font.family: Style.monoFamily
                font.pixelSize: Style.caption
            }
            Pressable {
                id: holder
                width: holdWord.implicitWidth + Style.stepGroup * 2
                height: Sizes.buttonHeight
                accessibleName: holdWord.text
                activeFocusOnTab: true
                FocusRing {}
                onClicked: { page.forceActiveFocus(); links.held = !links.held; }
                Keys.onReturnPressed: holder.clicked()
                Text {
                    id: holdWord
                    anchors.centerIn: parent
                    text: links.held ? Words.tr("Go on") : Words.tr("Hold")
                    color: Theme.foreground
                    font.family: Style.uiFamily
                    font.pixelSize: Style.body
                }
            }
        }

        ConnectionsPage {
            id: page
            anchors.fill: parent
            store: links
            onCloseRequested: Qt.quit()
        }
    }

    Component.onCompleted: page.forceActiveFocus()
}
