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
            Row {
                anchors.left: parent.left
                anchors.leftMargin: Style.stepBlock
                anchors.verticalCenter: parent.verticalCenter
                spacing: page.compact ? Style.stepGroup : Style.stepRegion

                Repeater {
                    model: [
                        { id: "world",     label: "World" },
                        { id: "timer",     label: "Timer" },
                        { id: "stopwatch", label: "Stopwatch" },
                        { id: "weather",   label: "Weather" }
                    ]
                    delegate: Item {
                        required property var modelData
                        readonly property bool chosen: page.mode === modelData.id
                        width: tabLbl.implicitWidth
                        height: Style.barHeight

                        Text {
                            id: tabLbl
                            anchors.verticalCenter: parent.verticalCenter
                            text: modelData.label
                            color: chosen ? Theme.foreground : (tMa.containsMouse ? Theme.tint(0.75) : Theme.muted)
                            font.family: Style.uiFamily
                            font.pixelSize: page.compact ? Style.caption : Style.body
                            font.weight: chosen ? 600 : 400
                        }
                        Rectangle {
                            visible: chosen
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: Style.stepSnug
                            width: parent.width
                            height: 1.5
                            radius: 1
                            color: Theme.accent
                        }
                        MouseArea {
                            id: tMa
                            anchors.fill: parent
                            anchors.margins: -4
                            hoverEnabled: true
                            onClicked: page.mode = modelData.id
                        }
                    }
                }
            }

            Text {
                anchors.right: parent.right
                anchors.rightMargin: Style.stepBlock
                anchors.verticalCenter: parent.verticalCenter
                text: clockModel.clockFormat + "h"
                color: fmtMa.containsMouse ? Theme.foreground : Theme.muted
                font.family: Style.monoFamily
                font.pixelSize: Style.caption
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
