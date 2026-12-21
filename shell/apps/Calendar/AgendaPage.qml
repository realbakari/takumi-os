// The days ahead: today written out at the top, then each of the next thirty days that has anything on it under
// its heading ("Today", "Tomorrow", "Thursday 10 December"), each thing with its time, its mark and its place.
// Days with nothing are left out. Pressing a thing opens its day in the month. With nothing ahead, one calm
// page says so and offers the one thing to do. Find, at the top (Ctrl+F from any page), looks a year back and a
// year ahead: what holds the words, under the day it falls on, the same rows.
import QtQuick
import "../Look"
import "../Parts"

Item {
    id: page
    property var store: null                 // CalendarModel
    readonly property var ahead: store ? store.agenda : []
    readonly property bool writable: store !== null && store.problem === ""
    // As wide as the longest pair of times the clock writes: "10:00 – 22:00", or "10:00 AM – 12:00 PM".
    readonly property int timeWidth: Math.max(Sizes.timeColumn, Math.ceil(widest.advanceWidth) + Style.stepHair)
    TextMetrics {
        id: widest
        font.family: Style.uiFamily; font.pixelSize: Style.body; font.features: { "tnum": 1 }
        text: page.store && page.store.format === "12h" ? "10:00 AM – 12:00 PM" : "10:00 – 22:00"
    }
    signal opened(string date)
    signal add()
    signal leave()                           // Escape in an empty find: the keys go back to the page
    readonly property bool finding: store !== null && store.query.trim() !== ""
    function focusFind() { find.forceActiveFocus(); find.selectAll(); }

    // ---- Find
    Rectangle {
        id: findBox
        anchors.top: parent.top
        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.min(parent.width, Sizes.columnMax)
        height: Sizes.rowHeight - Style.stepItem
        radius: Style.rowRadius
        color: Theme.tint(Style.fillHover)
        border.width: find.activeFocus ? Style.hairline : 0
        border.color: Theme.accent
        Icon { id: findGlyph; anchors { left: parent.left; leftMargin: Style.stepGroup; verticalCenter: parent.verticalCenter } name: "search"; size: Style.icon }
        TextInput {
            id: find
            anchors { left: findGlyph.right; leftMargin: Style.stepItem; right: findCount.left; rightMargin: Style.stepItem; verticalCenter: parent.verticalCenter }
            font.family: Style.uiFamily
            font.pixelSize: Style.body
            color: Theme.foreground
            selectionColor: Theme.accentTint(Style.fillTileOn)
            selectedTextColor: Theme.foreground
            selectByMouse: true
            clip: true
            Accessible.name: Words.tr("Find in your calendar")
            onTextChanged: if (page.store) page.store.query = text
            Connections { target: page.store; function onQueryChanged() { if (find.text !== page.store.query) find.text = page.store.query; } }
            Keys.onEscapePressed: { if (text !== "") text = ""; else page.leave(); }
            // Enter opens the first day found from today on, else the last one before it.
            Keys.onReturnPressed: { const f = page.store ? page.store.found : []; if (f.length) page.opened((f.find(d => !d.past) || f[f.length - 1]).date); }
            Label {
                anchors.fill: parent
                visible: !find.text && !find.preeditText
                text: Words.tr("Find in your calendar")
                dim: Style.textFaint
                elide: Text.ElideRight
            }
        }
        Label {
            id: findCount
            anchors { right: parent.right; rightMargin: Style.stepGroup; verticalCenter: parent.verticalCenter }
            visible: page.finding && page.store.findRead && page.store.foundCount > 0
            text: Words.n(page.store ? page.store.foundCount : 0, "{n} found", "{n} found")
            font.pixelSize: Style.caption
            dim: Style.textDim
        }
    }
    Item {
        id: under
        anchors { top: findBox.bottom; topMargin: Style.stepRegion; left: parent.left; right: parent.right; bottom: parent.bottom }

        // ---- Found
        Label {
            visible: page.finding && (!page.store.findRead || page.store.found.length === 0)
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(parent.width, Sizes.columnMax)
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            elide: Text.ElideNone
            dim: Style.textDim
            text: !page.store || !page.store.findRead ? Words.tr("Looking a year back and a year ahead")
                : Words.tr("Nothing holds “{words}” from a year ago to a year ahead", { words: page.store.query.trim() })
        }
        Scroller {
            visible: page.finding && page.store.found.length > 0
            anchors.top: parent.top; anchors.bottom: parent.bottom
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(parent.width, Sizes.columnMax)
            Column {
                x: Style.stepItem
                width: parent.width - Style.stepItem * 2
                spacing: Style.stepRegion
                Repeater {
                    model: page.finding ? page.store.found : []
                    delegate: Column {
                        id: foundDay
                        required property var modelData
                        width: parent.width
                        spacing: Style.stepHair
                        Label { width: parent.width; height: Sizes.weekdayRow; micro: true; dim: foundDay.modelData.past ? Style.textFaint : Style.textMicro; text: foundDay.modelData.heading }
                        Rectangle { width: parent.width; height: Style.hairline; color: Theme.tint(0.08) }
                        Repeater {
                            model: foundDay.modelData.items
                            delegate: Thing { required property var modelData; item: modelData; date: foundDay.modelData.date; width: foundDay.width + Style.stepItem * 2 }
                        }
                    }
                }
            }
        }

        // ---- Nothing ahead
        Column {
            visible: !page.finding && page.ahead.length === 0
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
            visible: !page.finding && page.ahead.length > 0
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
                            delegate: Thing { required property var modelData; item: modelData; date: day.modelData.date; width: day.width + Style.stepItem * 2 }
                        }
                    }
                }
            }
        }
    }

    // One thing, in the days ahead and in what was found: its time, its mark, its title, its calendar and place.
    component Thing: Pressable {
        id: thing
        property var item: ({})
        property string date: ""
        x: -Style.stepItem
        height: Math.max(Sizes.rowHeight, lines.implicitHeight + Style.stepItem * 2)
        accessibleName: item.time + ", " + item.title
        onClicked: page.opened(date)
        Text {
            id: time
            x: Style.stepItem
            anchors.verticalCenter: parent.verticalCenter
            width: page.timeWidth
            text: thing.item.time ?? ""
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
            kind: thing.item.mark ?? ""
            tone: Sizes.tone(thing.item.colour)
        }
        Column {
            id: lines
            anchors.left: mark.right; anchors.leftMargin: Style.stepSnug
            anchors.right: parent.right; anchors.rightMargin: Style.stepItem
            anchors.verticalCenter: parent.verticalCenter
            Text {
                width: parent.width
                text: thing.item.title ?? ""
                color: Theme.foreground
                elide: Text.ElideRight
                textFormat: Text.PlainText
                horizontalAlignment: Text.AlignLeft
                font.family: Style.uiFamily
                font.pixelSize: Style.body
            }
            Text {
                visible: text !== ""
                width: parent.width
                text: [thing.item.calendar, thing.item.place].filter(w => w).join(" · ")
                color: Theme.muted
                elide: Text.ElideRight
                textFormat: Text.PlainText
                horizontalAlignment: Text.AlignLeft
                font.family: Style.uiFamily
                font.pixelSize: Style.caption
            }
        }
    }
}
