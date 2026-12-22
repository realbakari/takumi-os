//@ pragma NativeTextRendering
// Clock & World Time: live 24-hour solar horizon scrubbing, world cities seeded from Today,
// precision timer wired to `takumi timer`, and a centisecond chronometer.
// A standalone Quickshell window (qs -p, started by takumi clock open).
//
//   qs -p <this file> ipc call clock front        refreshes cities/timers and brings the window forward
//   qs -p <this file> ipc call clock page weather   the same, at one of its four pages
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
        function page(which: string): void { root.show(which); front(); }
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
            implicitWidth: Style.stepBlock + tabRow.implicitWidth + Style.stepRegion + format.implicitWidth + Style.stepItem
            BarTabs {
                id: tabRow
                anchors { left: parent.left; leftMargin: Style.stepBlock; verticalCenter: parent.verticalCenter }
                compact: page.compact
                tabs: [{ id: "world", label: Words.tr("World") }, { id: "timer", label: Words.tr("Timer") },
                       { id: "stopwatch", label: Words.tr("Stopwatch") }, { id: "weather", label: Words.tr("Weather") }]
                current: page.mode
                onChosen: id => page.mode = id
            }

            // 12 or 24 hours: a small button, a Tab stop with the ring like every bar action.
            Pressable {
                id: format
                keyboard: true
                anchors.right: parent.right
                anchors.rightMargin: Style.stepItem
                anchors.verticalCenter: parent.verticalCenter
                implicitWidth: formatWords.implicitWidth + Style.stepItem * 2
                width: implicitWidth
                height: Style.space(26)
                radius: Style.buttonRadius
                accessibleName: Words.tr("12 or 24 hours")
                onClicked: clockModel.toggleFormat()
                Label {
                    id: formatWords
                    anchors.centerIn: parent
                    text: clockModel.clockFormat + "h"
                    font.family: Style.monoFamily
                    font.pixelSize: Style.caption
                    dim: format.hovered || format.activeFocus ? 1 : Style.textDim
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

    function show(which) { if (["world", "timer", "stopwatch", "weather"].includes(which)) page.mode = which; }
    Component.onCompleted: {
        show(Quickshell.env("TAKUMI_CLOCK_PAGE") || "");
        page.forceActiveFocus();
    }
}
