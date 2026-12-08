// The days ahead: today written out at the top, then each of the next thirty days that has anything on it under
// its heading ("Today", "Tomorrow", "Thursday 10 December"), each thing with its time, its mark and its place.
// Days with nothing are left out. Pressing a thing opens its day in the month. With nothing ahead, one calm
// page says so and offers the one thing to do.
import QtQuick
import "../Look"
import "../Parts"

Item {
    id: page
    property var store: null                 // CalendarModel
    readonly property var ahead: store ? store.agenda : []
    readonly property bool writable: store !== null && store.problem === ""
    signal opened(string date)
    signal add()

    // ---- Nothing ahead
    Column {
        visible: page.ahead.length === 0
        anchors.centerIn: parent
        width: Math.min(parent.width, Style.space(360))
        spacing: Style.stepRegion
        Column {
            width: parent.width
            spacing: Style.stepItem
            Label {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                elide: Text.ElideNone
                font.pixelSize: Style.heading
                text: Words.n(Sizes.agendaDays, "Nothing in the next day", "Nothing in the next {n} days")
            }
            Label {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                elide: Text.ElideNone
                dim: Style.textDim
                text: Words.tr("Your events, the calendars you follow, reminders and birthdays come here as their days draw near.")
            }
        }
        Act {
            visible: page.writable
            anchors.horizontalCenter: parent.horizontalCenter
            strong: true
            text: Words.tr("Add an event")
            onClicked: page.add()
        }
    }

    // ---- The days
    Scroller {
        visible: page.ahead.length > 0
        anchors.top: parent.top; anchors.bottom: parent.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.min(parent.width, Sizes.columnMax)

        Column {
            x: Style.stepItem                // room for a row's wash to reach past its words
            width: parent.width - Style.stepItem * 2
            spacing: Style.stepRegion

            Label {
                width: parent.width
                wrapMode: Text.Wrap
                elide: Text.ElideNone
                font.pixelSize: Style.display
                font.weight: Font.DemiBold
                text: page.store ? page.store.todayLong : ""
            }
            Repeater {
                model: page.ahead
                delegate: Column {
                    id: day
                    required property var modelData
                    width: parent.width
                    spacing: Style.stepHair

                    Label {
                        width: parent.width
                        height: Sizes.weekdayRow
                        micro: true
                        text: day.modelData.heading
                    }
                    Rectangle { width: parent.width; height: Style.hairline; color: Theme.tint(0.08) }
                    Repeater {
                        model: day.modelData.items
                        delegate: Pressable {
                            id: thing
                            required property var modelData
                            x: -Style.stepItem
                            width: day.width + Style.stepItem * 2
                            height: Math.max(Sizes.rowHeight, lines.implicitHeight + Style.stepItem * 2)
                            accessibleName: modelData.time + ", " + modelData.title
                            onClicked: page.opened(day.modelData.date)

                            Text {
                                id: time
                                x: Style.stepItem
                                anchors.verticalCenter: parent.verticalCenter
                                width: Sizes.timeColumn
                                text: thing.modelData.time
                                color: Theme.withAlpha(Theme.foreground, Style.textDim)
                                elide: Text.ElideRight
                                font.family: Style.uiFamily
                                font.pixelSize: Style.body
                                font.features: { "tnum": 1 }
                            }
                            Mark {
                                id: mark
                                anchors.left: time.right; anchors.leftMargin: Style.stepItem
                                anchors.verticalCenter: parent.verticalCenter
                                kind: thing.modelData.mark
                                tone: Sizes.tone(thing.modelData.colour)
                            }
                            Column {
                                id: lines
                                anchors.left: mark.right; anchors.leftMargin: Style.stepSnug
                                anchors.right: parent.right; anchors.rightMargin: Style.stepItem
                                anchors.verticalCenter: parent.verticalCenter
                                Text {
                                    width: parent.width
                                    text: thing.modelData.title
                                    color: Theme.foreground
                                    elide: Text.ElideRight
                                    textFormat: Text.PlainText
                                    font.family: Style.uiFamily
                                    font.pixelSize: Style.body
                                }
                                Text {
                                    visible: text !== ""
                                    width: parent.width
                                    text: [thing.modelData.calendar, thing.modelData.place].filter(w => w).join(" · ")
                                    color: Theme.muted
                                    elide: Text.ElideRight
                                    textFormat: Text.PlainText
                                    font.family: Style.uiFamily
                                    font.pixelSize: Style.caption
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
