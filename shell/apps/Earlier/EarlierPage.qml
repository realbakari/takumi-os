// Earlier's window: the day (named in the window's bar) and the way to the days around it, a search, what kind of
// moment to show, the day's scale with its line, the moments themselves hour by hour, and in the footer where each
// source stands. Keyboard first: Up and Down go moment by moment, Left and Right hour by hour, Page Up and Page
// Down (or [ and ]) day by day, Home and End to the first and last; Tab chooses a moment's action and Enter presses
// it, and past the last one Tab goes on to the page's own buttons; Alt+1 to 6 choose what to show; typing searches the day; Esc clears the search, then closes. Nothing animates
// as you move: it is done many times a minute. See docs/earlier.md.
import QtQuick
import Quickshell
import "../Look"
import "../Parts"

FocusScope {
    id: page
    property var earlier: null                         // EarlierModel
    signal closeRequested()
    readonly property var info: earlier ? earlier.info : ({})
    readonly property var sources: info.sources ?? ({})
    // Local sizes, from the shell's scale (the shared Look is for every app, so Earlier keeps its own here).
    readonly property int pad: Style.stepRegionWide
    readonly property int headHeight: Style.space(56)
    readonly property int searchWidth: Style.space(240)
    readonly property int chipHeight: Style.space(28)
    readonly property int footHeight: Style.space(40)

    focus: true
    Keys.onPressed: event => {
        const m = page.earlier;
        const alt = event.modifiers & Qt.AltModifier, ctrl = event.modifiers & Qt.ControlModifier;
        if (alt && event.key >= Qt.Key_1 && event.key < Qt.Key_1 + m.filters.length) { m.filter = m.filters[event.key - Qt.Key_1].id; event.accepted = true; return; }
        switch (event.key) {
        case Qt.Key_Up: m.step(-1); break;
        case Qt.Key_Down: m.step(1); break;
        case Qt.Key_Left: if (search.activeFocus && search.text !== "") return; m.hour(-1); break;
        case Qt.Key_Right: if (search.activeFocus && search.text !== "") return; m.hour(1); break;
        case Qt.Key_PageUp: case Qt.Key_BracketLeft: m.goDay(page.info.prev); break;
        case Qt.Key_PageDown: case Qt.Key_BracketRight: if (page.info.next) m.goDay(page.info.next); break;
        case Qt.Key_Home: if (search.activeFocus) return; m.first(); break;
        case Qt.Key_End: if (search.activeFocus) return; m.last(); break;
        case Qt.Key_Tab: case Qt.Key_Backtab:
            if (page.away || !m.nextAction(event.key === Qt.Key_Tab ? 1 : -1)) return;
            break;
        case Qt.Key_Return: case Qt.Key_Enter: m.act(m.current, m.action); break;
        case Qt.Key_Escape:
            if (search.text !== "") { search.text = ""; page.forceActiveFocus(); }
            else if (m.filter !== "all") m.filter = "all";
            else page.closeRequested();
            break;
        default:
            if (ctrl && event.key === Qt.Key_F || event.key === Qt.Key_Slash && !search.activeFocus) { search.forceActiveFocus(); break; }
            if (!search.activeFocus && event.text.length === 1 && event.text > " " && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))) {
                search.text += event.text; search.forceActiveFocus(); break;
            }
            return;
        }
        if (page.away) page.Window.activeFocusItem.focus = false;   // the moments have the keys again
        event.accepted = true;
    }
    readonly property bool away: ![page, list].includes(Window.activeFocusItem) && !search.activeFocus   // one of the page's own buttons has them

    // The chosen moment stays in sight; the list jumps to it, it never scrolls there.
    Connections {
        target: page.earlier
        function onSelectedChanged() { Qt.callLater(page.keepInSight); }
        function onShownChanged() { Qt.callLater(page.keepInSight); }
        function onQueryChanged() {
            if (search.text !== page.earlier.query) search.text = page.earlier.query;
        }
    }

    function keepInSight() { if (page.earlier) momentFollow.row(page.earlier.selected); }

    // The band above the list and the footer stand on the page's own ground, over the list: a row's stroke icon
    // (Parts/Icon.qml, a Shape on the curve renderer) is not cut by the list's clip, so a row scrolled under
    // either is covered rather than drawn over the hour axis or the sources.
    Rectangle {
        id: band
        z: 1
        width: parent.width
        height: list.y
        color: Theme.background
    }

    // The day and its date are the window's bar (heading and sentence, earlier.qml), and the days around it are
    // named by weekday: said here in the language and its order (Words.date), from the plain days takumi earlier
    // day gives.
    function dayOf(ymd) { const p = String(ymd).split("-"); return new Date(Number(p[0]), Number(p[1]) - 1, Number(p[2]), 12); }
    readonly property bool near: info.title === "Today" || info.title === "Yesterday"
    readonly property string heading: !info.day ? "" : near ? Words.tr(info.title) : Words.date(dayOf(info.day), "dddd")
    readonly property string sentence: info.day ? Words.date(dayOf(info.day), near ? "dddd d MMMM" : "d MMMM yyyy") : ""

    // --- The days around it, and the search ---
    Item {
        id: head
        z: 2
        x: page.pad; width: parent.width - page.pad * 2
        readonly property bool stacked: width < search.width + days.implicitWidth + Style.stepGroup
        height: page.headHeight + (stacked ? days.implicitHeight + Style.stepItem : 0)
        Row {
            id: days
            x: 0
            y: head.stacked ? page.headHeight : (page.headHeight - height) / 2
            spacing: Style.space(6)
            ActionButton {
                keyboard: true
                visible: !!page.info.prev
                text: page.info.title === "Today" ? Words.tr("Go to yesterday") : Words.tr("Go to {day}", { day: Words.date(page.dayOf(page.info.prev), "dddd") })
                onClicked: page.earlier.goDay(page.info.prev)
            }
            ActionButton {
                keyboard: true
                visible: !!page.info.next
                text: page.info.nextName === "Today" ? Words.tr("Back to today") : Words.tr("Go to {day}", { day: Words.date(page.dayOf(page.info.next || page.info.day), "dddd") })
                onClicked: page.earlier.goDay(page.info.next)
            }
        }
        FindBox {
            id: search
            compact: true
            anchors.right: parent.right
            y: (page.headHeight - height) / 2
            width: Math.min(page.searchWidth, head.width / 2)
            hint: Words.tr("Search this day")
            Component.onCompleted: if (page.earlier) text = page.earlier.query
            onTextChanged: if (page.earlier) page.earlier.query = text
            // Enter acts on the moment chosen, as it does outside the field.
            Keys.onReturnPressed: page.earlier.act(page.earlier.current, page.earlier.action)
            Keys.onEnterPressed: page.earlier.act(page.earlier.current, page.earlier.action)
        }
    }

    // --- What to show: every kind, or one, each with how many ---
    Flow {
        id: kinds
        z: 2
        width: head.width
        x: page.pad
        anchors.top: head.bottom
        spacing: Style.space(4)
        Repeater {
            model: page.earlier ? page.earlier.filters : []
            delegate: Pressable {
                id: chip
                keyboard: true
                required property var modelData
                required property int index
                readonly property bool picked: page.earlier.filter === modelData.id
                width: chipRow.implicitWidth + Style.space(20); height: page.chipHeight
                radius: Math.min(height / 2, Style.buttonRadius)
                // The kind on show is the foreground's wash, never the accent: the accent is the moment and the line.
                color: pressed ? Theme.tint(Style.fillPressed) : picked ? Theme.tint(Style.fillCurrent) : hovered ? Theme.tint(Style.fillHover) : "transparent"
                // German keeps a noun's capital: only English lowers the kind's word.
                accessibleName: Words.tr("Show {kind}, Alt+{n}", { kind: Words.code === "" ? modelData.label.toLowerCase() : Words.tr(modelData.label), n: index + 1 })
                onClicked: page.earlier.filter = modelData.id
                Row {
                    id: chipRow
                    anchors.centerIn: parent
                    spacing: Style.space(6)
                    Label { id: kindWord; anchors.verticalCenter: parent.verticalCenter; text: Words.tr(chip.modelData.label); font.pixelSize: Style.caption; dim: chip.picked ? 1 : Style.textDim; font.weight: chip.picked ? Font.DemiBold : Font.Medium }
                    Label { anchors.baseline: kindWord.baseline; text: String(page.earlier.counts[chip.modelData.id] ?? 0); font.pixelSize: Style.micro; dim: Style.textFaint }
                }
            }
        }
    }

    // --- The day's scale ---
    DayScale {
        id: dayScale
        z: 2
        earlier: page.earlier
        x: page.pad
        anchors { top: kinds.bottom; topMargin: Style.space(16) }
        width: parent.width - page.pad * 2
        height: implicitHeight
    }
    Rectangle {
        id: rule
        z: 2
        x: page.pad; anchors { top: dayScale.bottom; topMargin: Style.space(8) }
        width: parent.width - page.pad * 2; height: Style.hairline
        color: Theme.tint(Style.lineHair)
    }

    // --- The moments ---
    ListView {
        id: list
        onHeightChanged: Qt.callLater(page.keepInSight)
        x: page.pad - Style.space(8)
        anchors { top: rule.bottom; topMargin: Style.space(4); bottom: foot.top }
        width: parent.width - (page.pad - Style.space(8)) * 2
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        Follow { id: momentFollow; view: list }
        Fades { view: list }
        spacing: Style.rowGap
        highlightFollowsCurrentItem: false
        // The moments' place among the Tab stops; the page moves along them, as when it has the keys itself.
        activeFocusOnTab: true
        keyNavigationEnabled: false
        Accessible.role: Accessible.List
        Accessible.name: page.heading
        visible: !!page.earlier && page.earlier.shown.length > 0
        model: page.earlier ? page.earlier.shown : []
        delegate: MomentRow {
            earlier: page.earlier
            keys: !page.away
            onChose: page.earlier.select(index)
            onActed: i => { page.earlier.select(index); page.earlier.act(modelData, i); }
            onChore: argv => page.earlier.run(argv)
        }
    }
    EmptyDay {
        earlier: page.earlier
        anchors { top: rule.bottom; bottom: foot.top; left: parent.left; right: parent.right }
        visible: !!page.earlier && page.earlier.loaded && page.earlier.shown.length === 0
        onChore: argv => page.earlier.run(argv)
    }

    // --- Where each source stands, and the keys ---
    Item {
        id: foot
        z: 2
        anchors.bottom: parent.bottom
        width: parent.width; height: Math.max(page.footHeight, footRow.implicitHeight + Style.stepGroup)
        Rectangle { anchors.fill: parent; color: Theme.background }
        Rectangle { width: parent.width; height: Style.hairline; color: Theme.tint(Style.lineHair) }
        Flow {
            id: footRow
            width: parent.width - page.pad * 2
            x: page.pad
            anchors.verticalCenter: parent.verticalCenter
            spacing: Style.stepSnug
            // Two statements, each its own: on one line with a dot between when both fit, as the bar's sentence
            // has; otherwise each on a line of its own, the second kept with its button. Never more than two lines.
            readonly property bool oneLine: backupLine.implicitWidth + between.implicitWidth + appsLine.implicitWidth + spacing * 2 <= width
            Label {
                id: backupLine
                width: Math.min(implicitWidth, footRow.width)
                height: Style.space(24)
                font.pixelSize: Style.caption
                dim: Style.textMicro
                elide: Text.ElideRight
                text: page.earlier && page.earlier.indexing && page.sources.backups === "on" ? Words.tr("Reading the backups on {place}…", { place: page.sources.place })
                    : page.sources.backups === "off" ? Words.tr("Backups are off: files show from their own times")
                    : (page.sources.backupWords ?? "")
            }
            Label {
                id: between
                visible: footRow.oneLine
                height: Style.space(24)
                leftPadding: Style.stepTight
                rightPadding: Style.stepTight
                font.pixelSize: Style.caption
                dim: Style.textFaint
                text: "·"
            }
            Row {
                id: appsLine
                spacing: Style.stepSnug
                Label {
                    width: Math.min(implicitWidth, footRow.width - (appsToggle.visible ? appsToggle.width + appsLine.spacing : 0))
                    height: Style.space(24)
                    font.pixelSize: Style.caption
                    dim: Style.textMicro
                    elide: Text.ElideRight
                    text: page.sources.apps === "off" ? Words.tr("App history is off") : Words.tr("App history stays on this computer")
                }
                ActionButton {
                    id: appsToggle
                    keyboard: true
                    quiet: true
                    visible: page.sources.apps !== undefined
                    text: page.sources.apps === "off" ? Words.tr("Turn on") : Words.tr("Turn off")
                    accessibleName: page.sources.apps === "off" ? Words.tr("Turn on app history") : Words.tr("Turn off app history")
                    onClicked: page.earlier.run(["takumi", "earlier", "apps", page.sources.apps === "off" ? "on" : "off"])
                }
            }
        }
        Label {
            anchors { right: parent.right; rightMargin: page.pad; verticalCenter: parent.verticalCenter }
            font.pixelSize: Style.caption
            dim: Style.textFaint
            text: Words.tr("↑↓ moments · ←→ hours · PgUp PgDn days · Tab, Enter act")
            // The keys only where there is room beside where the sources stand: never drawn over them.
            visible: footRow.x + footRow.childrenRect.width + Style.space(24) + implicitWidth + page.pad <= foot.width
        }
    }

    // The reading failed: say so in place of a blank page, with the reason and Try again.
    ReadFailed {
        anchors.centerIn: parent
        z: 3
        visible: !!page.earlier && !page.earlier.loaded && page.earlier.readFailed
        title: Words.tr("Could not read your day")
        why: page.earlier ? page.earlier.readWhy : ""
        onRetry: page.earlier.load()
    }
}
