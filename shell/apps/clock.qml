// Clock & World Time: live 24-hour solar horizon scrubbing, world cities synced with Today,
// precision timer wired to `takumi timer`, and a centisecond chronometer.
// A standalone Quickshell window (qs -p, started by takumi clock open).
//
//   qs -p <this file> ipc call clock front   refreshes cities/timers and brings the window forward
import QtQuick
import Quickshell
import Quickshell.Io
import "Look"
import "Parts"
import "Shared"
import "Clock"

ShellRoot {
    id: root

    ClockModel { id: clockModel }

    IpcHandler {
        target: "clock"
        function front(): void {
            win.visible = true;
            clockModel.refresh();
        }
    }

    FloatingWindow {
        id: win
        title: "Clock"  // words: desktop entry Name, so the Core names it
        implicitWidth: Sizes.windowWidth
        implicitHeight: Sizes.windowHeight
        color: Theme.background
        AppSurface {}
        onVisibleChanged: if (!visible) Qt.quit()

        ClockPage {
            id: page
            anchors.fill: parent
            store: clockModel
            onCloseRequested: Qt.quit()
        }
    }

    Component.onCompleted: {
        const at = Quickshell.env("TAKUMI_CLOCK_PAGE") || "";
        if (["timer", "stopwatch", "weather"].indexOf(at) >= 0) page.mode = at;
        page.forceActiveFocus();
    }
}
