// A month as the command laid it out: seven columns under the weekdays' names, a row for each week. A day
// shows its number (today's on the accent, the one filled thing on the page; a day of another month dimmed) and
// as many things as it has room for, one line each: a rail in its calendar's colour, its words in full ink, and in a cell
// with the room, when it starts. When there are more, the last line says how many. The day chosen is washed.
// How many lines fit is worked out from the room a cell has: in a short cell a dot says the day has something.
import QtQuick
import "../Look"
import "../Parts"

Item {
    id: grid
    property var month: null                 // CalendarModel.month
    property string chosen: ""               // the day on show
    property bool twelve: false              // the clock's format
    FontMetrics { id: titleMetrics; font.family: Style.uiFamily; font.pixelSize: Style.micro }
    readonly property bool timed: cellWidth >= Sizes.timeAbove   // a cell wide enough to say when
    signal picked(string date)
    // The week the chosen day is in, for the page to bring into sight
    function row() { return month ? weeks.itemAt(month.weeks.findIndex(w => w.days.some(d => d.date === chosen))) : null; }

    readonly property int rows: month ? Math.max(1, month.weeks.length) : 5
    readonly property real cellWidth: width / 7
    readonly property real cellHeight: Math.max(0, height - Sizes.weekdayRow) / rows
    // No shorter than this: every week as tall as a day's number on its disc, with its dot beside it
    readonly property real least: Sizes.weekdayRow + rows * (Sizes.todayDisc + (Style.stepTight + Style.stepHair) * 2)
    // Lines under the number: as many things as the cell is tall for, the last line counting the rest when there are more.
    readonly property int lines: Math.max(0, Math.min(6, Math.floor((cellHeight - Sizes.dayNumber - Style.stepTight * 2) / Sizes.itemLine)))
    function shown(count) { return count <= lines ? count : Math.max(0, lines - 1); }

    // The weekdays, by their initials, over their columns
    Repeater {
        model: grid.month ? grid.month.weekdays : []
        delegate: Label {
            required property var modelData
            required property int index
            // Over the days' numbers: an initial centred on the number's disc, a short name from its left edge
            x: Math.round(index * grid.cellWidth) + Style.stepHair + Style.stepTight
            readonly property bool useShort: grid.cellWidth >= Sizes.dayWords
            width: useShort ? Math.floor(grid.cellWidth) - Style.stepItem * 2 : Sizes.todayDisc
            horizontalAlignment: useShort ? Text.AlignLeft : Text.AlignHCenter
            height: Sizes.weekdayRow
            micro: true
            text: useShort ? modelData.short : modelData.initial
            Accessible.name: modelData.name
        }
    }

    Repeater {
        id: weeks
        model: grid.month ? grid.month.weeks : []
        delegate: Item {
            id: week
            required property var modelData
            required property int index
            y: Sizes.weekdayRow + Math.round(index * grid.cellHeight)
            width: grid.width
            height: Math.round(grid.cellHeight)

            Rectangle { width: parent.width; height: Style.hairline; color: Theme.tint(0.08) }
            // Its week number, faint, in the corner no day uses: a reading, never a call to look.
            Label {
                anchors { right: parent.right; rightMargin: Style.stepItem }
                y: Style.stepHair + Style.stepTight + Math.round((Sizes.todayDisc - height) / 2)   // on the days' own line
                z: 1   // over the day's wash
                // Its ISO 8601 week, as the command says (takumi calendar list --month); in a cell too short for a line it
                // keeps clear of the last day's dot, and is left out where the two do not fit side by side
                visible: !!week.modelData.week && (grid.lines > 0 || grid.cellWidth - Style.stepItem - implicitWidth
                                                   >= Style.stepHair + Style.stepTight * 2 + Sizes.todayDisc + Sizes.dot + Style.stepItem)
                text: week.modelData.week ? String(week.modelData.week) : ""
                font.family: Style.monoFamily; font.pixelSize: Style.micro; dim: Style.textFaint
                Accessible.name: Words.tr("Week {n}", { n: text })
            }

            Repeater {
                model: week.modelData.days
                delegate: Pressable {   // keys: the arrows
                    id: cell
                    required property var modelData
                    required property int index
                    readonly property bool current: grid.chosen === modelData.date
                    readonly property var items: modelData.items ?? []
                    readonly property int fits: grid.shown(items.length)
                    readonly property int more: items.length - fits
                    x: Math.round(index * grid.cellWidth) + Style.stepHair
                    y: Style.stepHair
                    width: Math.floor(grid.cellWidth) - Style.stepHair * 2
                    height: week.height - Style.stepHair * 2
                    // Nested corners: the day's wash is round by its number's disc and the room between them, so the wash
                    // holds the number with the same margin all round its corner.
                    radius: Sizes.todayDisc / 2 + Style.stepTight
                    scale: 1
                    color: current ? Theme.tint(Style.fillCurrent) : hovered ? Theme.tint(Style.fillHover) : "transparent"
                    accessibleName: modelData.long + (items.length > 0 ? ": " + items.map(i => i.title).join(", ") : "")
                    onClicked: grid.picked(modelData.date)

                    Rectangle {
                        id: number
                        x: Style.stepTight
                        y: Style.stepTight
                        width: Math.max(Sizes.todayDisc, numberText.implicitWidth + Style.stepItem); height: Sizes.todayDisc; radius: height / 2
                        color: cell.modelData.today ? Theme.accent : "transparent"
                        Text {
                            id: numberText
                            anchors.centerIn: parent
                            text: cell.modelData.number
                            color: cell.modelData.today ? Theme.accentInk
                                 : Theme.withAlpha(Theme.foreground, cell.modelData.inside ? (cell.items.length > 0 || cell.current ? 1 : Style.textDim) : Style.textFaint)
                            font.family: Style.uiFamily
                            font.pixelSize: Style.body
                            font.weight: cell.modelData.today ? Font.DemiBold : Font.Normal
                            font.features: { "tnum": 1 }
                        }
                    }
                    // A cell too short for a line still says the day has something on it
                    Rectangle {
                        visible: grid.lines === 0 && cell.items.length > 0
                        anchors.left: number.right; anchors.leftMargin: Style.stepTight
                        anchors.verticalCenter: number.verticalCenter
                        width: Sizes.dot; height: Sizes.dot; radius: width / 2
                        color: Sizes.tone(cell.items.length > 0 ? cell.items[0].colour : "")
                    }
                    Column {
                        x: Style.stepTight
                        y: Sizes.dayNumber + Style.stepTight
                        width: parent.width - Style.stepTight * 2
                        opacity: cell.modelData.inside ? 1 : Style.textFaint
                        Repeater {
                            model: cell.items.slice(0, cell.fits)
                            delegate: Item {
                                id: thing
                                required property var modelData
                                width: parent.width
                                height: Sizes.itemLine
                                readonly property bool dotted: modelData.mark === "dot"
                                // An event: a rail in its calendar's colour. Anything else: what it is, drawn small.
                                Rectangle {
                                    visible: thing.dotted
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: Sizes.rail; height: parent.height - Style.stepSnug; radius: width / 2
                                    color: Sizes.tone(thing.modelData.colour)
                                }
                                Icon {
                                    id: thingMark
                                    visible: !thing.dotted
                                    anchors.verticalCenter: parent.verticalCenter
                                    size: Style.micro
                                    name: thing.dotted ? "calendar" : thing.modelData.mark
                                    color: Theme.withAlpha(Theme.foreground, Style.textDim)
                                }
                                Text {
                                    id: thingTime
                                    visible: grid.timed && thing.modelData.allday !== true
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: visible ? String(thing.modelData.time).split(" ")[0] : ""
                                    color: Theme.withAlpha(Theme.foreground, Style.textFaint)
                                    font.family: Style.uiFamily
                                    font.pixelSize: Style.micro
                                    font.features: { "tnum": 1 }
                                }
                                Text {
                                    anchors.left: parent.left; anchors.leftMargin: thing.dotted ? Sizes.rail + Style.stepSnug : Style.micro + Style.stepTight
                                    anchors.right: thingTime.visible ? thingTime.left : parent.right
                                    anchors.rightMargin: thingTime.visible ? Style.stepTight : 0
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: thing.modelData.who && titleMetrics.advanceWidth(thing.modelData.title) > width ? thing.modelData.who : thing.modelData.title
                                    horizontalAlignment: Text.AlignLeft
                                    color: Theme.foreground
                                    elide: Text.ElideRight
                                    textFormat: Text.PlainText
                                    font.family: Style.uiFamily
                                    font.pixelSize: Style.micro
                                }
                            }
                        }
                        Text {
                            visible: cell.more > 0 && grid.lines > 0
                            x: Style.stepTight
                            width: parent.width - Style.stepTight
                            height: Sizes.itemLine
                            verticalAlignment: Text.AlignVCenter
                            text: Words.n(cell.more, "{n} more", "{n} more")
                            color: Theme.withAlpha(Theme.foreground, Style.textFaint)
                            elide: Text.ElideRight
                            font.family: Style.uiFamily
                            font.pixelSize: Style.micro
                        }
                    }
                }
            }
        }
    }
}
