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

    FloatingWindow {
        id: win
        title: "Calculator"  // words: desktop entry Name, so the Core names it
        implicitWidth: Sizes.windowWidth
        implicitHeight: Sizes.windowHeight
        color: Theme.background
        AppSurface {}
        onVisibleChanged: if (!visible) Qt.quit()

        CalcPage {
            id: page
            anchors.fill: parent
            onCloseRequested: Qt.quit()
        }
    }

    Component.onCompleted: page.forceActiveFocus()
}
