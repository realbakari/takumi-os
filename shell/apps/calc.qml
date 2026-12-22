//@ pragma NativeTextRendering
// Calculator: living math sheet with variables, unit conversion, scrubbable numbers, inline f(x) graphs,
// and a tactile keypad deck. A standalone Quickshell window (qs -p, started by takumi calc open).
//
//   qs -p <this file> ipc call calc front   brings the open window forward
import QtQuick
import Quickshell
import Quickshell.Io
import "Look"
import "Parts"
import "Shared"
import "Calc"

ShellRoot {
    id: root

    IpcHandler {
        target: "calc"
        function front(): void {
            win.visible = true;
        }
    }

    AppWindow {
        id: win
        title: "Calculator"  // words: desktop entry Name, so the Core names it
        preferredWidth: Sizes.windowWidth
        preferredHeight: Sizes.windowHeight
        color: Theme.background
        onVisibleChanged: if (!visible) { page.keep(); Qt.quit(); }
        sentence: page.said()
        sentenceFailed: page.copyFailed
        // The words that change the page; Ctrl+G, Tab and Ctrl+L do the same from the keys. How angles are
        // read is said only while a line uses sin, cos, tan or their inverses: the one time it changes an answer.
        actions: Row {
            spacing: Style.stepHair
            Act {
                visible: page.graphExpr !== ""
                text: Words.tr("Graph")
                lit: page.graphShown
                onClicked: page.hideGraph = !page.hideGraph
            }
            Act {
                visible: page.angled
                text: page.degrees ? Words.tr("Deg") : Words.tr("Rad")
                accessibleName: page.degrees ? Words.tr("Angles in degrees: press for radians") : Words.tr("Angles in radians: press for degrees")
                onClicked: page.degrees = !page.degrees
            }
            Act {
                text: Words.tr("Keypad")
                lit: page.showDeck
                onClicked: page.showDeck = !page.showDeck
            }
            Act {
                text: page.cleared ? Words.tr("Undo clear") : Words.tr("Clear")
                lit: !!page.cleared
                onClicked: page.cleared ? page.undoClear() : page.clearSheet()
            }
        }

        CalcPage {
            id: page
            anchors.fill: parent
            onCloseRequested: { keep(); Qt.quit(); }
        }
    }

    Component.onCompleted: page.forceActiveFocus()
}
