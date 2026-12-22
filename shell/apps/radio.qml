//@ pragma NativeTextRendering
// Radio: live stations from everywhere. What is on air, with the sound as it comes out, beside the world;
// the tuner, every station listed on one scale of distance from here; and the stations, yours and the
// directory's. Stations come from the open directory Radio
// Browser keeps and play in mpv on their own (lib/radio.sh), so the radio keeps playing with the window closed.
// A standalone Quickshell window (qs -p, started by takumi radio open). See docs/radio.md.
//
//   qs -p <this file> ipc call radio front   brings the window forward
import QtQuick
import Quickshell
import Quickshell.Io
import "Look"
import "Parts"
import "Shared"
import "Radio"

ShellRoot {
    id: root

    RadioModel { id: radio }

    IpcHandler {
        target: "radio"
        function front(): void { win.visible = true; radio.read(); }
    }

    AppWindow {
        id: win
        title: "Radio"  // words: desktop entry Name, so the Core names it
        preferredWidth: Sizes.windowWidth
        preferredHeight: Sizes.windowHeight
        color: Theme.background
        // Closing the window leaves the radio playing; takumi radio stop, or Stop here, ends it.
        onVisibleChanged: if (!visible) Qt.quit()
        sentence: page.said()
        // A station that did not start, or a directory that could not be reached, is said in red.
        sentenceFailed: radio.failedStation !== "" || (radio.failed && !radio.asking && radio.words !== "")

        FocusScope {
            anchors.fill: parent
            focus: true
            Keys.onPressed: event => {
                const ctrl = (event.modifiers & Qt.ControlModifier) !== 0;
                if (ctrl && (event.key === Qt.Key_W || event.key === Qt.Key_Q)) { Qt.quit(); event.accepted = true; }
                else if (ctrl && event.key === Qt.Key_F) { page.find(); event.accepted = true; }
                else if (event.key === Qt.Key_Space && radio.playing) { if (!event.isAutoRepeat) radio.act(["pause"]); event.accepted = true; }
            }
            RadioPage {
                id: page
                anchors.fill: parent
                anchors { leftMargin: Sizes.pad; rightMargin: Sizes.pad; topMargin: Sizes.pad }   // its lists run to the bottom edge
                store: radio
            }
        }
    }
}
