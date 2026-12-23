//@ pragma NativeTextRendering
// Kata: Takumi's own small language in a window. A file of plain lines is drawn as what it says, a plan with its steps and
// limits or an app with its sliders, switches and buttons, and follows the file as it is saved. A window of its own (qs -p,
// started by takumi kata open), never part of the shell. The commands (lib/kata.sh) read, check and run; this shows and
// asks, and nothing here runs a line by itself. See docs/kata.md.
//
//   TAKUMI_KATA_FILE                         the file to begin with; none, your katas
//   qs -p <this file> ipc call kata open <file>   the open window comes to it ("" for your katas)
import QtQuick
import Quickshell
import Quickshell.Io
import "Look"
import "Parts"
import "Shared"
import "Kata"

ShellRoot {
    id: root

    KataModel { id: kataModel; seen: win.visible }

    IpcHandler {
        target: "kata"
        function open(file: string): void { win.visible = true; kataModel.open(file); }
    }

    AppWindow {
        id: win
        // The Core names a window by its title, matched to its entry's Name (takumi-kata.desktop).
        title: "Kata"  // words: the window's title is its desktop entry's Name, so the Core names it
        preferredWidth: Sizes.windowWidth
        preferredHeight: Sizes.windowHeight
        minimumSize: Qt.size(Style.space(360), Style.space(360))
        color: Theme.background
        heading: kataModel.name || title
        sentence: kataModel.sentence
        sentenceFailed: kataModel.mistakes > 0
        // A plan half done is stopped with its window, and puts back what it did (takumi kata run hears the stop).
        onVisibleChanged: if (!visible) { kataModel.stopBuild(); Qt.quit(); }
        actions: Component {
            Row {
                spacing: Style.stepItem
                visible: kataModel.file !== ""
                enabled: kataModel.busy < 0 && !kataModel.waiting.length && !kataModel.making
                Verb {
                    small: true
                    visible: !!kataModel.shown && !kataModel.mistakes && !kataModel.projectFile
                    most: Style.space(130)
                    text: kataModel.shown?.yours ? Words.tr("Edit") : Words.tr("Make it yours")
                    onClicked: if (kataModel.shown.yours) kataModel.edit(); else kataModel.copy()
                }
                Verb { small: true; flat: true; text: Words.tr("Katas"); onClicked: kataModel.open("") }
            }
        }

        KataPage {
            anchors.fill: parent
            store: kataModel
        }
    }
    Component.onCompleted: kataModel.open(Quickshell.env("TAKUMI_KATA_FILE") || "")
}
