// Calendar: your events, the calendars you follow, reminders and birthdays, month by month. A window of its own
// (qs -p, started by takumi calendar open, which may name the page and the day to open on), never part of the
// shell: it imports the shell's look and parts, not its Core or Sky. The commands (lib/calendar.sh) do the work;
// this shows and asks. See docs/calendar.md.
//
//   qs -p <this file> ipc call calendar go <page> <day>   the open window reads its days again and goes there
import QtQuick
import Quickshell
import Quickshell.Io
import "Look"
import "Parts"
import "Shared"
import "Calendar"

ShellRoot {
    id: root

    CalendarModel { id: calendarModel }

    // Not "show": qs keeps that word for itself. An empty day keeps the day already chosen.
    IpcHandler {
        target: "calendar"
        function go(to: string, day: string): void {
            win.visible = true;
            calendarModel.read();
            page.go(to, day);
        }
    }

    AppWindow {
        id: win
        title: "Calendar"  // words: desktop entry Name, so the Core names it
        preferredWidth: Sizes.windowWidth
        preferredHeight: Sizes.windowHeight
        color: Theme.background
        onVisibleChanged: if (!visible) Qt.quit()
        // The five pages (Ctrl+1 to 5 from the keys), and what just happened at the right. An event the command did
        // not keep is said in the form instead, beside what was typed.
        toolbar: Item {
            Row {
                id: tabs
                enabled: !page.writing
                anchors { left: parent.left; leftMargin: Style.stepBlock; verticalCenter: parent.verticalCenter }
                spacing: Style.stepRegion
                Repeater {
                    model: [{ id: "week", label: Words.tr("Week") }, { id: "month", label: Words.tr("Month") }, { id: "year", label: Words.tr("Year") },
                            { id: "agenda", label: Words.tr("Agenda") }, { id: "reminders", label: Words.tr("Reminders") }]
                    delegate: Item {
                        id: tab
                        required property var modelData
                        readonly property bool current: page.mode === modelData.id
                        width: tabText.implicitWidth
                        height: Style.barHeight
                        Text {
                            id: tabText
                            anchors.verticalCenter: parent.verticalCenter
                            text: tab.modelData.label
                            color: tab.current || tabArea.containsMouse ? Theme.foreground : Theme.muted
                            font.family: Style.uiFamily
                            font.pixelSize: Style.body
                            font.weight: tab.current ? Font.DemiBold : Font.Normal
                        }
                        Rectangle {
                            visible: tab.current
                            anchors.bottom: parent.bottom; anchors.bottomMargin: Style.stepSnug
                            width: parent.width; height: Style.stepHair; radius: height / 2
                            color: Theme.accent
                        }
                        MouseArea {
                            id: tabArea
                            anchors.fill: parent; anchors.margins: -Style.stepTight
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: page.go(tab.modelData.id, "")
                        }
                    }
                }
            }
            Text {
                anchors { left: tabs.right; leftMargin: Style.stepRegion; right: parent.right; rightMargin: Style.stepItem; verticalCenter: parent.verticalCenter }
                horizontalAlignment: Text.AlignRight
                elide: Text.ElideLeft
                visible: !(page.writing && calendarModel.failed && calendarModel.saidBy === "save")
                text: calendarModel.said
                color: calendarModel.failed ? Theme.danger : Theme.muted
                textFormat: Text.PlainText
                font.family: Style.uiFamily
                font.pixelSize: Style.caption
            }
        }

        CalendarPage {
            id: page
            anchors.fill: parent
            store: calendarModel
            onCloseRequested: Qt.quit()
        }
    }

    Component.onCompleted: {
        const at = Quickshell.env("TAKUMI_CALENDAR_PAGE") || "";
        if (["week", "year", "agenda", "reminders"].indexOf(at) >= 0) page.mode = at;
        page.settle();
    }
}
