//@ pragma NativeTextRendering
// Pulse: what this computer is doing right now, program by program. The processor's last two minutes as
// ribbons, one a program; the programs, busiest first; memory and who holds it; what is waiting, and for
// what; and what is passing through the disk and the network. Every mark is a reading from /proc
// (lib/pulse.sh), taken while the window is open and never kept. A standalone Quickshell window (qs -p,
// started by takumi pulse open). See docs/pulse.md.
//
//   qs -p <this file> ipc call pulse front   brings the window forward
import QtQuick
import Quickshell
import Quickshell.Io
import "Look"
import "Parts"
import "Shared"
import "Pulse"

ShellRoot {
    id: root

    PulseModel { id: reading }

    IpcHandler {
        target: "pulse"
        function front(): void { win.visible = true; }
    }

    AppWindow {
        id: win
        title: "Pulse"  // words: desktop entry Name, so the Core names it
        preferredWidth: Sizes.windowWidth
        preferredHeight: Sizes.windowHeight
        color: Theme.background
        // Closing the window ends Pulse, and with it the reader.
        onVisibleChanged: if (!visible) Qt.quit()
        sentence: page.said()
        sentenceFailed: !!page.store && page.store.failed
        // The reader ended after reading: the last reading stays, and this reads again.
        actions: AppAction {
            id: again
            visible: !!page.store && page.store.failed && page.store.loaded
            width: againWord.implicitWidth + Style.stepGroup * 2
            height: Sizes.verb
            accessibleName: againWord.text
            onClicked: page.store.readAgain()
            Label { id: againWord; anchors.centerIn: parent; text: Words.tr("Try again"); color: again.ink; font.pixelSize: Style.body }
        }

        FocusScope {
            anchors.fill: parent
            focus: true
            Keys.onPressed: event => {
                const ctrl = (event.modifiers & Qt.ControlModifier) !== 0;
                if (ctrl && (event.key === Qt.Key_W || event.key === Qt.Key_Q)) { Qt.quit(); event.accepted = true; }
                else if (!ctrl && event.key === Qt.Key_M) { reading.byMemory = true; event.accepted = true; }
                else if (!ctrl && event.key === Qt.Key_P) { reading.byMemory = false; event.accepted = true; }
                else if (event.key === Qt.Key_Down) { reading.step(1); port.bring(page.chosenRow); event.accepted = true; }
                else if (event.key === Qt.Key_Up) { reading.step(-1); port.bring(page.chosenRow); event.accepted = true; }
                else if ((ctrl && event.key === Qt.Key_F) || (!ctrl && event.key === Qt.Key_Slash)) { page.focusFind(); event.accepted = true; }
                else if (event.key === Qt.Key_Escape) { if (reading.chosenId === -1 && reading.query !== "") reading.query = ""; reading.chosenId = -1; event.accepted = true; }
            }
            Scroller {
                id: port
                anchors.fill: parent
                foot: 0                 // the page keeps its own margin at the foot, and what is beside the programs runs through it
                PulsePage {
                    id: page
                    x: Sizes.pad
                    y: Sizes.pad
                    width: port.width - Sizes.pad * 2
                    room: port.height - Sizes.pad
                    height: Math.max(least, room)
                    store: reading
                }
            }
        }
    }
}
