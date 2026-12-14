// Clock & World Time: live 24-hour solar horizon scrubbing, world cities seeded from Today,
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

    AppWindow {
        id: win
        title: "Clock"  // words: desktop entry Name, so the Core names it
        preferredWidth: Sizes.windowWidth
        preferredHeight: Sizes.windowHeight
        color: Theme.background
        onVisibleChanged: if (!visible) Qt.quit()
        // The four pages, a hairline under the one shown (Ctrl+1 to 4 from the keys), and 12- or 24-hour at the right
        toolbar: Item {
            implicitWidth: Style.stepBlock + tabRow.implicitWidth + Style.stepRegion + format.implicitWidth + Style.stepBlock
            BarTabs {
                id: tabRow
                anchors { left: parent.left; leftMargin: Style.stepBlock; verticalCenter: parent.verticalCenter }
                compact: page.compact
                tabs: [{ id: "world", label: Words.tr("World") }, { id: "timer", label: Words.tr("Timer") },
                       { id: "stopwatch", label: Words.tr("Stopwatch") }, { id: "weather", label: Words.tr("Weather") }]
                current: page.mode
                onChosen: id => page.mode = id
            }

            Text {
                id: format
                anchors.right: parent.right
                anchors.rightMargin: Style.stepBlock
                anchors.verticalCenter: parent.verticalCenter
                text: clockModel.clockFormat + "h"
                color: fmtMa.containsMouse ? Theme.foreground : Theme.muted
                font.family: Style.monoFamily
                font.pixelSize: Style.caption
                activeFocusOnTab: true
                Accessible.role: Accessible.Button
                Accessible.name: Words.tr("12 or 24 hours")
                Accessible.onPressAction: clockModel.toggleFormat()
                Keys.onPressed: event => {
                    if (event.isAutoRepeat) return;
                    if ([Qt.Key_Return, Qt.Key_Enter, Qt.Key_Space].includes(event.key)) { event.accepted = true; clockModel.toggleFormat(); }
                }
                FocusRing {}
                MouseArea {
                    id: fmtMa
                    anchors.fill: parent
                    anchors.margins: -6
                    hoverEnabled: true
                    onClicked: clockModel.toggleFormat()
                }
            }
        }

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
