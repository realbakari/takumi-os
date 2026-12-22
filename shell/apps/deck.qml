//@ pragma NativeTextRendering
// The Audio Deck: sound as it travels through this computer, left to right: the apps that play, the output as
// it sounds now, and where it goes; under them the microphones, what the media keys control, and who hears the
// microphone. Every mark is something the sound server said (lib/audio.sh); the trace is the output itself,
// read while the window is open and never kept. A standalone Quickshell window (qs -p, started by
// takumi audio open). See docs/deck.md.
//
//   qs -p <this file> ipc call deck front   reads again and brings the window forward
import QtQuick
import Quickshell
import Quickshell.Io
import "Look"
import "Parts"
import "Shared"
import "Deck"

ShellRoot {
    id: root

    DeckModel { id: sound }

    IpcHandler {
        target: "deck"
        function front(): void {
            win.visible = true;
            sound.read();
        }
    }

    AppWindow {
        id: win
        title: "Audio Deck"  // words: desktop entry Name, so the Core names it
        preferredWidth: Sizes.windowWidth
        preferredHeight: Sizes.windowHeight
        // Narrower, two columns have no room for their words. Lower than the page needs, it scrolls (DeckPage.least).
        minimumSize: Qt.size(Style.space(480), Style.space(420))
        color: Theme.background
        // Closing the window ends the Audio Deck, and with it the level's reader.
        onVisibleChanged: if (!visible) Qt.quit()
        sentence: page.said()
        sentenceFailed: sound.failed !== ""

        FocusScope {
            anchors.fill: parent
            focus: true
            Keys.onPressed: event => {
                const ctrl = (event.modifiers & Qt.ControlModifier) !== 0;
                if (ctrl && (event.key === Qt.Key_W || event.key === Qt.Key_Q)) { Qt.quit(); event.accepted = true; }
                else if (event.key === Qt.Key_Space) {
                    // With no player, Space says why nothing happened instead of doing nothing unseen.
                    if (!event.isAutoRepeat) {
                        if (sound.player) sound.act(["media", "play-pause"]);
                        else sound.say(Words.tr("Space plays and pauses, and no app is playing music or video"));
                    }
                    event.accepted = true;
                }
                // M: one press, one change; held, it does not flicker (sound.mute says what it wants, never "toggle").
                else if (event.key === Qt.Key_M && sound.out) { if (!event.isAutoRepeat) sound.mute(!sound.out.muted); event.accepted = true; }
            }
            Scroller {
                id: port
                anchors.fill: parent
                foot: Sizes.pad
                DeckPage {
                    id: page
                    x: Sizes.pad
                    y: Sizes.pad
                    width: port.width - Sizes.pad * 2
                    height: Math.max(least, port.height - Sizes.pad * 2)
                    store: sound
                }
            }
        }
    }
}
