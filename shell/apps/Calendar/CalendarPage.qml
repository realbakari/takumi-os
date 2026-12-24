// Calendar's window: five pages, named in the window's bar with what just happened at its right (calendar.qml).
// Week, Month and Year are the same days at three distances, under one heading with three quiet words to move
// through them (Left, Right and T do the same) and a line to add an event in a sentence. Week: the hours, each
// thing as long as it lasts, now as a line (WeekGrid). Month: what is on each day in words (MonthGrid). Year: how
// full each day is, so the open weeks show (YearGrid). The day chosen is written out beside the week or the month
// in a wide window, under it in a narrow one (DayPane); where the week needs the width for its own words, the day
// comes beside it only when it is pressed. Agenda: the days ahead. Reminders: what is waiting to ring.
// Everything shown comes from `takumi calendar list` and every change is a command (CalendarModel.qml); this lays
// out what it is given.
// What is yours has the strongest ink and the most room; the accent marks today, now and what is chosen, and
// nothing else. Nothing moves when a key is pressed.
//
// Keys: Ctrl+1 to 5 the pages; Ctrl+N a new event on the day chosen; Left, Right and T through the weeks, months
// or years, while no line is being typed on; Return keeps what is being written, and in a week that has the whole
// width brings the day chosen beside it; Esc steps back, out of a question, then the form, then that day, then what
// was typed, and then closes the window.
import QtQuick
import "../Look"
import "../Parts"

FocusScope {
    id: page
    property var store: null                 // CalendarModel
    property string mode: "month"            // week | month | year | agenda | reminders
    readonly property bool dated: mode === "week" || mode === "month" || mode === "year"   // the three that share the days
    readonly property string yearShown: store && store.chosen ? store.chosen.slice(0, 4) : ""
    function countYear() { if (mode === "year" && yearShown !== "" && store) store.count(yearShown); }
    onModeChanged: { countYear(); dayOut = false; }
    onYearShownChanged: countYear()
    // One step back or on, at the distance on show
    // A week said plainly: its things, and the hours of it they take. A thing with no end takes half an hour, as the
    // week draws it; an all-day thing counts as a thing and takes no hours.
    function weekSaid() {
        const days = store.week ? store.week.days : [];
        let things = 0, taken = 0;
        for (const d of days) for (const i of d.items) {
            things += 1;
            const from = String(i.start), to = String(i.end || i.start);
            if (i.allday === true || from.indexOf("T") < 0) continue;
            const a = from.slice(0, 10) < d.date ? 0 : Number(from.slice(11, 13)) * 60 + Number(from.slice(14, 16));
            const b = to.slice(0, 10) > d.date ? 1440 : Number(to.slice(11, 13)) * 60 + Number(to.slice(14, 16));
            taken += Math.max(30, b - a);
        }
        if (things === 0) return Words.tr("Nothing on it yet");
        const hours = Math.round(taken / 30) / 2;
        return Words.n(things, "{n} thing", "{n} things") + (taken > 0 ? " · " + Words.n(hours, "{n} hour taken", "{n} hours taken", { n: Words.figure(hours) }) : "");
    }

    function step(by) {
        if (!ready) return;
        if (mode === "week") store.choose(store.shift(store.chosen, by * 7));
        else if (mode === "year") store.choose(store.shiftYear(store.chosen, by));
        else if (by < 0) store.previous(); else store.next();
    }
    readonly property bool ready: store !== null && store.loaded
    readonly property bool wide: width >= Sizes.wideAbove
    // The day's column gives way before the days do: a quarter of the window, between its two widths
    readonly property real paneWidth: Math.round(Math.max(Sizes.paneMin, Math.min(Sizes.paneWidth, frame.width * 0.26)))
    // The week's subject is its hours: where the day beside it would leave a day too narrow for the names in it, the
    // week keeps the whole width, and the day chosen comes when it is pressed (or written in) and goes the same way.
    readonly property bool weekWhole: mode === "week" && wide
        && (frame.width - paneWidth - Style.stepRegion * 2 - Sizes.hourGutter) / 7 < Sizes.dayWords
    property bool dayOut: false
    readonly property bool daySeen: mode !== "year" && (!weekWhole || dayOut || writing)
    function pressDay(date) {
        pane.askId = "";
        dayOut = !(dayOut && date === store.chosen);
        store.chosen = date;
        rest();
    }
    readonly property bool writable: ready && store.problem === ""
    readonly property bool writing: pane.writing             // an event is being written: the pages wait
    signal closeRequested()

    // Nothing being typed: the keys are the page's own (the month's, when it is on show).
    function rest() { keys.forceActiveFocus(); }
    function settle() { if (mode === "reminders") reminders.take(); else if (!pane.writing) rest(); }
    // go: to a page, and on the month's to a day (takumi calendar open month 2026-12-24).
    function go(to, day) {
        if (["week", "month", "year", "agenda", "reminders"].indexOf(to) < 0) to = "month";
        if (pane.writing) return;
        pane.askId = "";
        mode = to;
        if (day && store) store.choose(day);
        Qt.callLater(page.settle);
    }
    // Find: the Agenda's field, from any page (Ctrl+F).
    function find() { if (pane.writing) return; mode = "agenda"; Qt.callLater(() => agenda.focusFind()); }
    function write() { if (mode !== "month" && mode !== "week") go("month", ""); pane.write(null); }
    function back() {
        if (dated) {
            if (pane.back()) return true;
            if (weekWhole && dayOut) { dayOut = false; return true; }
            if (quick.text !== "") { quick.text = ""; rest(); return true; }
            if (quick.active) { rest(); return true; }
        }
        if (mode === "reminders" && reminders.typed) { reminders.clear(); return true; }
        return false;
    }

    // The pages are drawn once the days are read: only then is there anything to give the keys to.
    onReadyChanged: Qt.callLater(page.settle)
    Connections {
        target: page.store
        function onFinished(what, ok, id) {
            if (what !== "add" || !quick.submitted) return;
            quick.submitted = false;
            if (!ok) return;
            quick.text = "";
            if (quick.active) page.rest();
        }
    }
    Keys.onPressed: event => {
        if (event.isAutoRepeat && (event.key === Qt.Key_Escape || event.modifiers & Qt.ControlModifier)) {
            event.accepted = true;
            return;
        }
        if (event.key === Qt.Key_Escape) { if (!page.back()) page.closeRequested(); event.accepted = true; }
        else if (event.modifiers & Qt.ControlModifier) {
            const to = { [Qt.Key_1]: "week", [Qt.Key_2]: "month", [Qt.Key_3]: "year", [Qt.Key_4]: "agenda", [Qt.Key_5]: "reminders" }[event.key];
            if (to) { page.go(to, ""); event.accepted = true; }
            else if (event.key === Qt.Key_L && page.dated && page.writable && !pane.writing) { quick.take(); event.accepted = true; }
            else if (event.key === Qt.Key_N && page.writable && !pane.writing) { page.write(); event.accepted = true; }
            else if (event.key === Qt.Key_F && !pane.writing) { page.find(); event.accepted = true; }
        }
    }
    // Where the keys are while no line is being typed on. The arrows walk the days, Up and Down a week at a time; a week's
    // days lie side by side, so there they move its hours. Page Up and Page Down go one month, week or year at a time.
    Item {
        id: keys
        focus: true
        Accessible.role: Accessible.Cell
        Accessible.name: page.dated && page.ready && page.store.day ? page.store.day.long : ""
        function walk(by) { pane.askId = ""; page.store.walk(by); Qt.callLater(() => { if (page.mode === "month") dated.bring(grid.row()); }); }
        Keys.onPressed: event => {
            if (!page.dated || !page.ready || pane.writing || (event.modifiers & (Qt.ControlModifier | Qt.AltModifier))) return;
            const week = page.mode === "week";
            switch (event.key) {
            case Qt.Key_Left: walk(-1); break;
            case Qt.Key_Right: walk(1); break;
            case Qt.Key_Up: if (week) weekGrid.hours(-1); else walk(-7); break;
            case Qt.Key_Down: if (week) weekGrid.hours(1); else walk(7); break;
            case Qt.Key_PageUp: page.step(-1); break;
            case Qt.Key_PageDown: page.step(1); break;
            case Qt.Key_T: page.store.toToday(); break;
            case Qt.Key_Return: case Qt.Key_Enter:
                if (page.weekWhole) page.dayOut = !page.dayOut;
                else if (page.mode === "year") page.go("month", page.store.chosen);
                else return;
                break;
            default: return;
            }
            event.accepted = true;
        }
    }
    // A press on nothing gives the keys back to the page
    MouseArea { anchors.fill: parent; onPressed: page.rest() }

    Item {
        id: frame
        x: Sizes.pad
        y: Sizes.pad
        width: page.width - Sizes.pad * 2
        height: page.height - Sizes.pad - Sizes.foot

        // Your events or the calendars you follow could not be read: say so, and write nothing
        Text {
            id: trouble
            visible: page.ready && page.store.problem !== ""
            width: parent.width
            wrapMode: Text.Wrap
            text: page.store ? page.store.problem : ""
            color: Theme.waitingText
            textFormat: Text.PlainText
            font.family: Style.uiFamily
            font.pixelSize: Style.body
        }

        Item {
            id: body
            visible: page.ready
            anchors.top: trouble.visible ? trouble.bottom : parent.top
            anchors.topMargin: trouble.visible ? Style.stepBlock : 0
            anchors.bottom: parent.bottom
            width: parent.width

            // ---- Week, Month, Year: the same days at three distances. In a short window the page is as tall as
            // its days need and scrolls; the week's hours, the year and the day keep their own wheel inside it.
            Scroller {
                id: dated
                visible: page.dated
                anchors.fill: parent
                foot: 0
                Item {
                    id: monthPage
                    width: dated.width
                    height: tall
                    // In a narrow window an event being written has the whole page; otherwise the month keeps its
                    // column, and the day is beside it or under it.
                    readonly property bool gridShown: page.wide || !pane.writing
                    readonly property bool beside: page.wide && page.daySeen             // the day has its own column
                    readonly property bool under: !page.wide && page.mode !== "year"     // the day is under the days
                    readonly property real columnWidth: beside ? width - page.paneWidth - Style.stepRegion * 2 : width
                    readonly property real gridTop: Sizes.titleRow + Style.stepItem + Style.fieldHeight + Style.stepGroup
                    readonly property real legendRoom: legend.visible ? Sizes.legendHeight + Style.stepItem : 0
                    // The days are never shorter than they read (each grid says how short that is), and the day under
                    // them keeps a few lines of its own: a window shorter than that scrolls.
                    readonly property real gridLeast: page.mode === "week" ? weekGrid.least : page.mode === "year" ? yearGrid.least : grid.least
                    readonly property real gap: under ? Style.stepBlock * 2 : 0                   // between the days and the day under them
                    readonly property real least: gridTop + gridLeast + legendRoom + (under ? gap + Sizes.paneLeast : 0)
                    readonly property real tall: gridShown ? Math.max(dated.height, least) : dated.height
                    readonly property real gridHeight: {
                        const room = tall - gridTop - legendRoom;
                        return Math.max(0, !under ? room : Math.max(gridLeast, Math.min(room - gap - Sizes.paneLeast, Math.round(room * 0.52))));
                    }
                    readonly property real paneTop: page.wide || !gridShown ? 0 : gridTop + gridHeight + legendRoom + gap

                    Item {
                        id: column
                        enabled: !pane.writing
                        visible: monthPage.gridShown
                        width: monthPage.columnWidth
                        height: parent.height

                        // The month's name, and the three words that move it
                        Item {
                            id: titleRow
                            width: parent.width
                            height: Sizes.titleRow
                            Row {
                                id: heading
                                // What is left beside the month's name for its sentence: a sentence that does not fit
                                // whole is not shown at all.
                                readonly property bool yearFirst: page.mode !== "year" && Words.yearFirst
                                readonly property real spare: width - (monthName.visible ? monthName.implicitWidth + spacing : 0) - (yearFirst ? yearBefore : yearName).implicitWidth - spacing
                                anchors.left: parent.left
                                anchors.right: moves.left; anchors.rightMargin: Style.stepItem
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: Style.stepItem
                                clip: true
                                // Japanese and Chinese say the year first, with its mark: 2026年 12月.
                                Text {
                                    id: yearBefore
                                    visible: heading.yearFirst
                                    anchors.baseline: monthName.baseline
                                    text: page.ready && page.store.month ? page.store.month.year + "年" : ""
                                    color: yearName.color
                                    font: yearName.font
                                }
                                Text {
                                    id: monthName
                                    visible: page.mode !== "year"
                                    width: Math.max(0, Math.min(implicitWidth, heading.width - heading.spacing
                                        - (heading.yearFirst ? yearBefore : yearName).implicitWidth))
                                    fontSizeMode: Text.HorizontalFit
                                    minimumPixelSize: Style.body
                                    elide: Text.ElideRight
                                    text: page.ready && page.store.month ? page.store.month.name : ""
                                    color: Theme.foreground
                                    font.family: Style.uiFamily
                                    font.pixelSize: Style.display
                                    font.weight: Font.DemiBold
                                    font.letterSpacing: Style.display * Style.tracking(Style.display)
                                }
                                Text {
                                    id: yearName
                                    visible: !heading.yearFirst
                                    anchors.baseline: page.mode === "year" ? undefined : monthName.baseline      // 12月 is drawn in a taller font than 2026
                                    text: page.mode === "year" ? page.yearShown : page.ready && page.store.month ? page.store.month.year : ""
                                    color: page.mode === "year" ? Theme.foreground : Theme.withAlpha(Theme.foreground, Style.textDim)
                                    font.weight: page.mode === "year" ? Font.DemiBold : Font.Normal
                                    font.family: Style.uiFamily
                                    font.pixelSize: Style.display
                                    font.letterSpacing: Style.display * Style.tracking(Style.display)
                                    font.features: { "tnum": 1 }
                                }
                                // The week in a sentence: how much is on it, and how many of its hours are taken
                                Text {
                                    visible: page.mode === "week" && page.ready && page.store.week !== null && implicitWidth <= heading.spare
                                    anchors.verticalCenter: parent.verticalCenter
                                    anchors.verticalCenterOffset: Style.stepTight
                                    leftPadding: Style.stepItem
                                    text: page.mode === "week" && page.ready && page.store.week !== null ? page.weekSaid() : ""
                                    color: Theme.withAlpha(Theme.foreground, Style.textDim)
                                    font.family: Style.uiFamily
                                    font.pixelSize: Style.body
                                    font.features: { "tnum": 1 }
                                }
                                // The year in a sentence: how much is on it, and when it is fullest
                                Text {
                                    visible: page.mode === "year" && page.ready && page.store.fullYear === page.yearShown && implicitWidth <= heading.spare
                                    anchors.verticalCenter: parent.verticalCenter
                                    anchors.verticalCenterOffset: Style.stepTight
                                    leftPadding: Style.stepItem
                                    text: !page.ready ? "" : page.store.fullDays === 0 ? Words.tr("Nothing on it yet")
                                        : Words.n(page.store.fullThings, "{n} thing", "{n} things") + " " + Words.n(page.store.fullDays, "on {n} day", "on {n} days")
                                          + (page.store.fullMonth >= 0 ? " · " + Words.tr("{month} is the fullest", { month: Words.locale.standaloneMonthName(page.store.fullMonth, Locale.LongFormat) }) : "")
                                    color: Theme.withAlpha(Theme.foreground, Style.textDim)
                                    font.family: Style.uiFamily
                                    font.pixelSize: Style.body
                                }
                            }
                            Row {
                                id: moves
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                Pressable {
                                    width: Sizes.buttonHeight; height: Sizes.buttonHeight
                                    accessibleName: page.mode === "week" ? Words.tr("The week before") : page.mode === "year" ? Words.tr("The year before") : Words.tr("The month before")
                                    keyboard: true
                                    onClicked: { page.step(-1); page.rest(); }
                                    Icon { anchors.centerIn: parent; name: "chevron"; rotation: 180 }
                                }
                                Act { text: Words.tr("Today"); onClicked: { page.store.toToday(); page.rest(); } }
                                Pressable {
                                    width: Sizes.buttonHeight; height: Sizes.buttonHeight
                                    accessibleName: page.mode === "week" ? Words.tr("The week after") : page.mode === "year" ? Words.tr("The year after") : Words.tr("The month after")
                                    keyboard: true
                                    onClicked: { page.step(1); page.rest(); }
                                    Icon { anchors.centerIn: parent; name: "chevron" }
                                }
                            }
                        }
                        // An event in a sentence
                        TypeBox {
                            id: quick
                            visible: page.writable
                            mark: "calendar"
                            y: Sizes.titleRow + Style.stepItem
                            width: parent.width
                            hint: Words.tr("Add an event: Lunch with Ana Friday 1pm")
                            most: 200
                            // A delayed save belongs to this draft, never the next one.
                            property bool submitted: false
                            onTextChanged: submitted = false
                            onAccepted: if (text.trim() && page.store.add(text)) submitted = true
                        }
                        WeekGrid {
                            id: weekGrid
                            visible: page.mode === "week"
                            y: monthPage.gridTop
                            width: parent.width
                            height: monthPage.gridHeight
                            week: page.ready && visible ? page.store.week : null
                            weekdays: page.ready && page.store.month ? page.store.month.weekdays : []
                            chosen: page.ready ? page.store.chosen : ""
                            twelve: page.ready && page.store.format === "12h"
                            onPicked: date => page.pressDay(date)
                            onWanted: (date, from) => { if (page.writable) { pane.askId = ""; page.store.chosen = date; pane.writeAt(from); } }
                        }
                        YearGrid {
                            id: yearGrid
                            visible: page.mode === "year"
                            y: monthPage.gridTop
                            width: parent.width
                            height: monthPage.gridHeight
                            year: visible ? page.yearShown : ""
                            today: page.ready ? page.store.today : ""
                            chosen: page.ready ? page.store.chosen : ""
                            full: page.ready && page.store.fullYear === page.yearShown ? page.store.full : ({})
                            weekdays: page.ready && page.store.month ? page.store.month.weekdays : []
                            firstDay: page.ready ? page.store.firstDay : 1
                            onPicked: date => page.go("month", date)
                            onOpened: date => page.go("month", date)
                        }
                        MonthGrid {
                            id: grid
                            visible: page.mode === "month"
                            twelve: page.ready && page.store.format === "12h"
                            y: monthPage.gridTop
                            width: parent.width
                            height: monthPage.gridHeight
                            month: page.ready ? page.store.month : null
                            chosen: page.ready ? page.store.chosen : ""
                            onPicked: date => { pane.askId = ""; page.store.chosen = date; page.rest(); }
                        }
                        // The calendars you follow, each by its colour; one whose copy is missing is dimmed
                        Row {
                            id: legend
                            visible: page.ready && page.store.calendars.length > 0
                            y: monthPage.gridTop + monthPage.gridHeight + Style.stepItem
                            width: parent.width
                            height: Sizes.legendHeight
                            spacing: Style.stepBlock
                            clip: true
                            Repeater {
                                model: page.ready ? page.store.calendars : []
                                delegate: Row {
                                    id: followed
                                    required property var modelData
                                    height: Sizes.legendHeight
                                    spacing: Style.stepHair
                                    opacity: modelData.here ? 1 : Style.textFaint
                                    Mark { anchors.verticalCenter: parent.verticalCenter; tone: Sizes.tone(followed.modelData.colour) }
                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: followed.modelData.name
                                        width: Math.min(implicitWidth, legend.width / Math.min(3, page.store.calendars.length) - Style.stepBlock)   // one long name leaves the others in sight
                                        elide: Text.ElideRight
                                        color: Theme.withAlpha(Theme.foreground, Style.textDim)
                                        textFormat: Text.PlainText
                                        font.family: Style.uiFamily
                                        font.pixelSize: Style.micro
                                    }
                                }
                            }
                        }
                    }
                    // The line between the month and the day: beside it, or under it
                    Rectangle {
                        visible: monthPage.gridShown && page.daySeen
                        x: page.wide ? monthPage.columnWidth + Style.stepRegion : 0
                        y: page.wide ? 0 : monthPage.paneTop - Style.stepBlock
                        width: page.wide ? Style.hairline : parent.width
                        height: page.wide ? parent.height : Style.hairline
                        color: Theme.tint(0.08)
                    }
                    DayPane {
                        id: pane
                        visible: page.daySeen
                        folds: page.weekWhole
                        x: page.wide ? monthPage.columnWidth + Style.stepRegion * 2 : 0
                        y: monthPage.paneTop
                        width: page.wide ? page.paneWidth : parent.width
                        height: parent.height - y
                        store: page.store
                        onSettled: page.rest()
                        onFolded: { page.dayOut = false; page.rest(); }
                    }
                }
            }

            // ---- Agenda
            AgendaPage {
                id: agenda
                visible: page.mode === "agenda"
                anchors.fill: parent
                store: page.store
                onOpened: date => page.go("month", date)
                onAdd: page.write()
                onLeave: page.rest()
            }

            // ---- Reminders
            RemindersPage {
                id: reminders
                visible: page.mode === "reminders"
                anchors.fill: parent
                store: page.store
            }
        }
    }

    // The first reading failed: say so in place of a blank page, with the reason and Try again.
    ReadFailed {
        anchors.centerIn: parent
        z: 3
        visible: !!page.store && !page.store.loaded && page.store.readFailed
        title: Words.tr("Could not read your calendar")
        why: page.store ? page.store.readWhy : ""
        onRetry: page.store.read()
    }
}
