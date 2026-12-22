//@ pragma NativeTextRendering
// Music: the songs in your Music folder, by album. What plays, with its picture, where it is in the song and what
// comes next; beside it your albums, or one album's songs. Songs play in mpv on their own (lib/music.sh), so the
// music keeps playing with the window closed. A standalone Quickshell window (qs -p, started by takumi music
// open). See docs/music.md.
//
//   qs -p <this file> ipc call music front   brings the window forward
import QtQuick
import Quickshell
import Quickshell.Io
import "Look"
import "Parts"
import "Shared"
import "Music"

ShellRoot {
    id: root

    MusicModel { id: music }

    IpcHandler {
        target: "music"
        function front(): void { win.visible = true; music.read(); }
    }

    AppWindow {
        id: win
        title: "Music"  // words: desktop entry Name, so the Core names it
        preferredWidth: Sizes.windowWidth
        preferredHeight: Sizes.windowHeight
        color: Theme.background
        // Closing the window leaves the music playing; takumi music stop, or Stop here, ends it.
        onVisibleChanged: if (!visible) Qt.quit()
        sentence: page.said()
        actions: page.barActions

        FocusScope {
            anchors.fill: parent
            focus: true
            Keys.onPressed: event => {
                const ctrl = (event.modifiers & Qt.ControlModifier) !== 0;
                if (ctrl && (event.key === Qt.Key_W || event.key === Qt.Key_Q)) { Qt.quit(); event.accepted = true; }
                else if (ctrl && event.key === Qt.Key_R) { if (!event.isAutoRepeat) music.look(); event.accepted = true; }
                else if (ctrl && event.key === Qt.Key_F) { page.find(); event.accepted = true; }
                else if (event.key === Qt.Key_Space && music.playing) { if (!event.isAutoRepeat) music.act(["pause"]); event.accepted = true; }
                else if (event.key === Qt.Key_Escape && page.open !== null) { page.back(); event.accepted = true; }
            }
            MusicPage {
                id: page
                anchors.fill: parent
                anchors { leftMargin: Sizes.pad; rightMargin: Sizes.pad; topMargin: Sizes.pad }   // its lists run to the bottom edge
                store: music
            }
        }
    }
}
