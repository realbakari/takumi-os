// Clock: the time here, large; the world lit as it is at that moment, with the cities you keep on it; the
// cities' own times under it. Dragging the map moves the hour for all of it. A timer that is Takumi's own
// (it runs in the Core too) and a stopwatch are the other two pages.
import QtQuick
import "../Look"
import "../Parts"
import "WorldData.js" as World
import "../Look/Sun.js" as Sun

FocusScope {
    id: page
    required property var store
    signal closeRequested()

    property string mode: "world"         // "world" | "timer" | "stopwatch" | "weather"
    property int scrubMinutes: 0
    property bool choosingFace: false
    onModeChanged: choosingFace = false
    property bool addingCity: false
    property string cityQuery: ""

    property int presetMinutes: 10
    property string timerLabel: ""

    property bool swRunning: false
    property double swStartMs: 0
    property double swAccumMs: 0
    property double swNowMs: 0
    property var swLaps: []

    readonly property bool compact: width < Style.space(460)
    readonly property int viewMinute: Math.floor(viewEpoch / 60)
    readonly property bool wide: page.width >= Sizes.wideAbove

    // The wide layout's measure grows with the window, so a full screen is used and not left as margins.

    readonly property int measure: Math.max(Sizes.wideMax, Math.min(Sizes.wideMost, Math.round(width * Sizes.wideShare)))
    readonly property double swElapsedMs: swRunning ? (swAccumMs + Math.max(0, swNowMs - swStartMs)) : swAccumMs
    readonly property int viewEpoch: store.nowSec + scrubMinutes * 60
    readonly property var localInfo: store.formatAtOffset(viewEpoch, store.localOffset, store.localOffset)
    readonly property var liveLocalInfo: store.formatAtOffset(store.nowSec, store.localOffset, store.localOffset)

    // "4 cities · night in 2 · Tokyo is furthest ahead, 9 hours": counted from the cities and the sun.
    function citiesSaid() {
        var list = cityEntries, sub = Sun.subsolarPoint(viewEpoch), dark = 0, far = null;
        for (var i = 0; i < list.length; i++) {
            var c = list[i];
            if (c.lat !== undefined && Sun.sunHeight(c.lat, c.lon, sub) < 0) dark++;
            var gap = c.offset - store.localOffset;
            if (gap !== 0 && (far === null || Math.abs(gap) > Math.abs(far.gap))) far = { city: c.city, gap: gap };
        }
        var out = Words.n(list.length, "{n} city", "{n} cities") + " · " + (dark === 0 ? Words.tr("day in all of them") : dark === list.length ? Words.tr("night in all of them") : Words.tr("night in {n}", { n: dark }));
        if (far) {
            var hours = Math.round(Math.abs(far.gap) / 360) / 10;
            out += " · " + (far.gap > 0 ? Words.tr("{city} is furthest ahead, {hours} h", { city: far.city, hours: hours }) : Words.tr("{city} is furthest behind, {hours} h", { city: far.city, hours: hours }));
        }
        return out;
    }

    // The cities with their time at the hour shown, and where they are for the map
    readonly property var cityEntries: {
        var list = store.cities || [];
        var out = [];
        for (var i = 0; i < list.length; i++) {
            var c = list[i];
            var info = store.formatAtOffset(viewMinute * 60, Number(c.offset) || 0, store.localOffset);
            var at = World.findCoords(c.city, "") || (c.lat !== undefined ? c : null) || World.findCoords("", c.zone);
            out.push({
                city: c.city,
                zone: c.zone,
                offset: Number(c.offset) || 0,
                diff: c.diff || "",
                lat: at ? at.lat : undefined,
                lon: at ? at.lon : undefined,
                hm: info.hm,
                ampm: info.ampm,
                dayShift: info.dayShift,
                dayLabel: info.dayLabel
            });
        }
        return out;
    }

    readonly property var suggestedCities: World.searchCities(cityQuery, store.cities || [])

    readonly property var runningTimer: {
        var list = store.activeTimers || [];
        for (var i = 0; i < list.length; i++) {
            if (list[i].at > store.nowSec) return list[i];
        }
        return null;
    }
    readonly property int timerRemSec: runningTimer ? Math.max(0, runningTimer.at - store.nowSec) : 0
    readonly property int timerTotalSec: runningTimer ? Math.max(1, runningTimer.at - (runningTimer.made || (runningTimer.at - 60))) : (presetMinutes * 60)

    function formatScrubBadge(mins) {
        if (mins === 0) return "";
        var sign = mins > 0 ? "+" : "−";
        var abs = Math.abs(mins);
        var h = Math.floor(abs / 60);
        var m = abs % 60;
        if (h > 0 && m > 0) return sign + h + "h " + m + "m";
        if (h > 0) return sign + h + "h";
        return sign + m + "m";
    }

    function formatDurSec(sec) {
        var s = Math.max(0, Math.floor(sec));
        var h = Math.floor(s / 3600);
        var m = Math.floor((s % 3600) / 60);
        var r = s % 60;
        var pad = function(v) { return v < 10 ? "0" + v : String(v); };
        return h > 0 ? (h + ":" + pad(m) + ":" + pad(r)) : (pad(m) + ":" + pad(r));
    }

    function formatSwMs(ms) {
        var total = Math.max(0, Math.floor(ms));
        var mins = Math.floor(total / 60000);
        var secs = Math.floor((total % 60000) / 1000);
        var cs = Math.floor((total % 1000) / 10);
        var pad = function(v) { return v < 10 ? "0" + v : String(v); };
        return pad(mins) + ":" + pad(secs) + "." + pad(cs);
    }

    function toggleStopwatch() {
        var now = Date.now();
        if (swRunning) {
            swAccumMs += Math.max(0, now - swStartMs);
            swRunning = false;
        } else {
            swStartMs = now;
            swNowMs = now;
            swRunning = true;
        }
    }

    function lapStopwatch() {
        if (!swRunning) return;
        // Take the time of the press, independent of the display refresh timer.
        swNowMs = Date.now();
        var prevTotal = swLaps.length > 0 ? swLaps[0].totalMs : 0;
        if (swElapsedMs <= prevTotal) return;
        var next = swLaps.slice();
        next.unshift({ num: next.length + 1, splitMs: swElapsedMs - prevTotal, totalMs: swElapsedMs });
        swLaps = next;
    }

    function resetStopwatch() {
        swRunning = false;
        swAccumMs = 0;
        swStartMs = 0;
        swNowMs = 0;
        swLaps = [];
    }

    Timer {
        interval: 33
        running: page.swRunning
        repeat: true
        onTriggered: page.swNowMs = Date.now()
    }

    Keys.onPressed: event => {
        if (event.key === Qt.Key_Escape) {
            if (page.choosingFace) { page.choosingFace = false; faceToggle.forceActiveFocus(); event.accepted = true; return; }
            if (page.addingCity) { page.addingCity = false; page.cityQuery = ""; event.accepted = true; return; }
            if (page.scrubMinutes !== 0) { page.scrubMinutes = 0; event.accepted = true; return; }
            page.closeRequested(); event.accepted = true;
        } else if (event.key === Qt.Key_1 && (event.modifiers & Qt.ControlModifier)) {
            page.mode = "world"; event.accepted = true;
        } else if (event.key === Qt.Key_2 && (event.modifiers & Qt.ControlModifier)) {
            page.mode = "timer"; event.accepted = true;
        } else if (event.key === Qt.Key_3 && (event.modifiers & Qt.ControlModifier)) {
            page.mode = "stopwatch"; event.accepted = true;
        } else if (event.key === Qt.Key_4 && (event.modifiers & Qt.ControlModifier)) {
            page.mode = "weather"; event.accepted = true;
        } else if (page.mode === "stopwatch" && event.modifiers === Qt.NoModifier) {
            if (event.key === Qt.Key_Space) {
                if (!event.isAutoRepeat) page.toggleStopwatch();
            } else if (event.key === Qt.Key_L) {
                if (!event.isAutoRepeat) page.lapStopwatch();
            } else if (event.key === Qt.Key_R && !page.swRunning) {
                if (!event.isAutoRepeat) page.resetStopwatch();
            } else return;
            event.accepted = true;
        }
    }

    // The column: inset from the window's edge by the same margin as every other app's; only a wide window
    // keeps a measure, centred, so a full screen is not one long line.
    Item {
        id: frame
        readonly property int inset: page.compact ? Style.stepGroup : Sizes.pad
        width: Math.min(page.width - inset * 2, page.wide ? page.measure : page.width)
        height: page.height - inset * 2
        x: Math.round((page.width - width) / 2)
        y: inset

        // Top borderless header with hairline underline tabs
        Item {
            id: headBar
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: Sizes.headerHeight

            Row {
                anchors.left: parent.left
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
                        height: Sizes.headerHeight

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

            // Right of the header: 12- or 24-hour
            Row {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: Style.stepBlock


                Text {
                    text: page.store.clockFormat + "h"
                    color: fmtMa.containsMouse ? Theme.foreground : Theme.muted
                    font.family: Style.monoFamily
                    font.pixelSize: Style.caption
                    MouseArea {
                        id: fmtMa
                        anchors.fill: parent
                        anchors.margins: -6
                        hoverEnabled: true
                        onClicked: page.store.toggleFormat()
                    }
                }
            }
        }

        // The weather: what changes next, 24 hours drawn, ten days and the measures (WeatherPage.qml)
        WeatherPage {
            visible: page.mode === "weather"
            active: page.mode === "weather"
            anchors.top: headBar.bottom
            anchors.topMargin: Style.stepBlock
            anchors.bottom: parent.bottom
            anchors.horizontalCenter: parent.horizontalCenter
            width: parent.width
            store: page.store
        }

        // ============================================================
        // MODE 1: WORLD TIME + VISUALIZATIONS + UNLIMITED CITIES
        // ============================================================
        Item {
            id: worldPage
            visible: page.mode === "world"
            anchors.top: headBar.bottom
            anchors.topMargin: Style.stepBlock
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom

            Column {
                id: topBlock
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                spacing: Style.stepBlock

                // Hero local time + scrub snap + Add city trigger
                Item {
                    width: parent.width
                    id: hero
                    height: heroCol.implicitHeight

                    Column {
                        id: heroCol
                        anchors.left: parent.left
                        spacing: Style.stepSnug

                        Row {
                            spacing: Style.stepSnug

                            Text {
                                text: page.localInfo.hm
                                color: Theme.foreground
                                font.family: Style.uiFamily
                                font.pixelSize: page.compact ? Style.space(44) : page.wide ? Sizes.heroClockWide : Sizes.heroClock
                                font.weight: 200
                                font.letterSpacing: page.wide ? -4 : -3
                            }
                            Column {
                                anchors.bottom: parent.bottom
                                anchors.bottomMargin: Style.stepGroup
                                spacing: Style.stepHair

                                Text {
                                    visible: page.scrubMinutes === 0
                                    text: ":" + page.localInfo.secs
                                    color: Theme.muted
                                    font.family: Style.monoFamily
                                    font.pixelSize: Style.title
                                    font.weight: 400
                                }
                                Text {
                                    visible: page.localInfo.ampm !== ""
                                    text: page.localInfo.ampm
                                    color: Theme.muted
                                    font.family: Style.monoFamily
                                    font.pixelSize: Style.micro
                                    font.weight: 500
                                }
                            }
                        }

                        Row {
                            spacing: Style.stepItem
                            Text {
                                text: page.store.localCity
                                width: Math.min(implicitWidth, hero.width * 0.42)
                                elide: Text.ElideRight
                                color: Theme.foreground
                                font.family: Style.uiFamily
                                font.pixelSize: Style.body
                                font.weight: 500
                            }
                            Text {
                                visible: !page.compact
                                text: "·  " + page.store.formatDateLine(page.viewEpoch, page.store.localOffset)
                                color: Theme.muted
                                font.family: Style.uiFamily
                                font.pixelSize: Style.body
                            }
                            Text {
                                visible: hero.width > Style.space(550)
                                text: "·  " + page.store.formatUtcOffset(page.store.localOffset)
                                color: Theme.muted
                                font.family: Style.monoFamily
                                font.pixelSize: Style.caption
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }
                    }

                    AppAction {
                        id: faceToggle
                        objectName: "lockClockButton"
                        visible: !page.addingCity && page.scrubMinutes === 0
                        anchors { right: parent.right; top: parent.top }
                        height: Style.space(32)
                        width: faceText.visible ? faceText.implicitWidth + Style.space(42) : height
                        accessibleName: page.choosingFace ? Words.tr("Done") : Words.tr("Lock screen clock")
                        selected: page.choosingFace
                        onClicked: {
                            page.choosingFace = !page.choosingFace;
                            if (page.choosingFace) styles.focusSelected();
                            else forceActiveFocus();
                        }
                        Icon {
                            anchors { left: parent.left; leftMargin: (parent.height - width) / 2; verticalCenter: parent.verticalCenter }
                            name: "lock"; size: Style.iconSmall
                            color: page.choosingFace ? Theme.accent : Theme.foreground
                        }
                        Label {
                            id: faceText
                            visible: hero.width > Style.space(430) && implicitWidth < hero.width * 0.38
                            anchors { left: parent.left; leftMargin: parent.height; verticalCenter: parent.verticalCenter }
                            text: faceToggle.accessibleName
                            font.pixelSize: Style.caption
                        }
                    }

                    // Right-side live status: scrub snap or "+ Add city" toggle
                    Column {
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        spacing: Style.stepSnug

                        Text {
                            visible: page.scrubMinutes !== 0
                            anchors.right: parent.right
                            text: page.formatScrubBadge(page.scrubMinutes) + "  ·  Now"
                            color: Theme.accent
                            font.family: Style.monoFamily
                            font.pixelSize: Style.caption
                            font.weight: 500
                            MouseArea {
                                anchors.fill: parent
                                anchors.margins: -6
                                cursorShape: Qt.PointingHandCursor
                                onClicked: page.scrubMinutes = 0
                            }
                        }

                        // With no cities yet, the action stands beside the empty line under the map instead.
                        Text {
                            visible: page.addingCity || page.cityEntries.length > 0
                            anchors.right: parent.right
                            text: page.addingCity ? Words.tr("Done") : Words.tr("+ Add city")
                            color: page.addingCity ? Theme.accent : (addToggleMa.containsMouse ? Theme.foreground : Theme.muted)
                            font.family: Style.uiFamily
                            font.pixelSize: Style.caption
                            font.weight: 500
                            MouseArea {
                                id: addToggleMa
                                anchors.fill: parent
                                anchors.margins: -6
                                hoverEnabled: true
                                onClicked: {
                                    page.choosingFace = false; page.addingCity = !page.addingCity;
                                    if (page.addingCity) cityInput.forceActiveFocus();
                                    else page.cityQuery = "";
                                }
                            }
                        }
                    }
                }

                // The cities in a sentence: how many, and in how many of them it is night at the hour shown.
                Label {
                    id: summary
                    visible: !page.choosingFace && (page.store.noticeText !== "" || page.cityEntries.length > 0)
                    width: parent.width
                    dim: page.store.noticeText ? 1 : Style.textDim
                    text: page.store.noticeText || (cityList.activeFocus && cityList.count > 1
                        ? Words.tr("Move a city with Alt + ↑ or ↓") : page.citiesSaid())
                }

                LockStyles {
                    id: styles
                    previewTime: page.localInfo.hm
                    width: parent.width
                    visible: page.choosingFace
                    onFinished: { page.choosingFace = false; faceToggle.forceActiveFocus(); }
                }
                TerminatorMap {
                    // Keep the map in proportion and reserve at least two rows for the list.
                    readonly property real room: worldPage.height - hero.height - summary.height
                        - 4 * Style.stepBlock - 2 * Sizes.cityRowHeight
                    visible: !page.choosingFace && !page.addingCity && width >= Style.space(228)
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: Math.max(0, Math.min(parent.width, room * 360 / (north - south)))
                    epochSec: page.viewEpoch
                    scrubMinutes: page.scrubMinutes
                    homeCity: page.store.localCity
                    home: World.findCoords(page.store.localCity, page.store.localZone) || page.store.homePlace
                    cities: page.cityEntries.filter(c => c.lat !== undefined).map(c => ({ city: c.city, lat: c.lat, lon: c.lon,
                        label: c.city + "  " + c.hm + (c.ampm ? " " + c.ampm.toLowerCase() : "") }))
                    onScrubChanged: mins => page.scrubMinutes = mins
                }

                // Adding a city: a field, and the catalogue's cities that match under it
                Column {
                    visible: page.addingCity
                    width: parent.width
                    spacing: Style.stepItem

                    Item {
                        width: parent.width
                        height: Sizes.fieldHeight

                        Rectangle {
                            anchors.bottom: parent.bottom
                            width: parent.width
                            height: Style.hairline
                            color: cityInput.activeFocus ? Theme.accent : Theme.tint(0.16)
                        }

                        TextInput {
                            id: cityInput
                            enabled: page.addingCity   // hidden, it takes no keys
                            anchors.left: parent.left
                            anchors.right: addConfirmLbl.left
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.rightMargin: Style.stepGroup
                            text: page.cityQuery
                            onTextEdited: page.cityQuery = text
                            selectionColor: Theme.accentTint(Style.fillTileOn)
                            selectedTextColor: Theme.foreground
                            color: Theme.foreground
                            font.family: Style.uiFamily
                            font.pixelSize: Style.body
                            clip: true

                            Keys.onReturnPressed: {
                                if (text.trim() !== "") {
                                    page.store.addCity(text);
                                    page.cityQuery = "";
                                }
                            }
                            Keys.onEnterPressed: {
                                if (text.trim() !== "") {
                                    page.store.addCity(text);
                                    page.cityQuery = "";
                                }
                            }

                            Text {
                                anchors.fill: parent
                                verticalAlignment: Text.AlignVCenter
                                visible: cityInput.text === ""
                                text: "A city, or a zone like America/Chicago"
                                color: Theme.muted
                                font.family: Style.uiFamily
                                font.pixelSize: Style.body
                            }
                        }

                        Text {
                            id: addConfirmLbl
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Add"
                            color: page.cityQuery.trim() !== "" ? Theme.accent : Theme.muted
                            font.family: Style.uiFamily
                            font.pixelSize: Style.caption
                            font.weight: 500
                            MouseArea {
                                anchors.fill: parent
                                anchors.margins: -6
                                onClicked: {
                                    if (page.cityQuery.trim() !== "") {
                                        page.store.addCity(page.cityQuery);
                                        page.cityQuery = "";
                                    }
                                }
                            }
                        }
                    }

                    Flow {
                        width: parent.width
                        spacing: Style.stepGroup

                        Repeater {
                            model: page.suggestedCities
                            delegate: Text {
                                required property var modelData
                                text: "+ " + modelData.city
                                color: sugMa.containsMouse ? Theme.accent : Theme.muted
                                font.family: Style.uiFamily
                                font.pixelSize: Style.caption
                                MouseArea {
                                    id: sugMa
                                    anchors.fill: parent
                                    anchors.margins: -4
                                    hoverEnabled: true
                                    onClicked: {
                                        page.store.addCity(modelData.city, modelData.zone);
                                        page.cityQuery = "";
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // No cities yet: the sentence, and the way to add one beside it (under it, when there is no room).
            Flow {
                visible: page.cityEntries.length === 0 && !page.addingCity
                anchors.top: topBlock.bottom
                anchors.topMargin: Style.stepRegion
                anchors.left: parent.left
                anchors.right: parent.right
                spacing: Style.stepGroup
                Label {
                    width: Math.min(implicitWidth, parent.width)
                    height: Math.max(Sizes.chipHeight, implicitHeight)
                    text: Words.tr("No other cities yet. Add one to see its time and where it is in the day.")
                    color: Theme.muted
                    wrapMode: Text.WordWrap
                    font.weight: Font.Normal
                }
                Pressable {
                    width: addFirstWords.implicitWidth + Style.stepGroup * 2
                    height: Sizes.chipHeight
                    radius: height / 2
                    raised: true
                    accessibleName: addFirstWords.text
                    onClicked: { page.addingCity = true; cityInput.forceActiveFocus(); }
                    Label {
                        id: addFirstWords
                        anchors.centerIn: parent
                        text: Words.tr("Add a city")
                        font.pixelSize: Style.caption
                    }
                }
            }

            // The cities, a hairline between them
            ListView {
                id: cityList
                objectName: "worldClocks"
                anchors.top: topBlock.bottom
                anchors.topMargin: Style.stepBlock
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                // Time and offsets are row data, not the model. Replacing the model
                // every second discards focus, pointer presses and scroll position.
                model: page.cityEntries.length
                clip: true
                activeFocusOnTab: count > 0
                keyNavigationEnabled: true
                highlightMoveDuration: 0
                boundsBehavior: Flickable.StopAtBounds
                Accessible.role: Accessible.List
                Accessible.name: Words.tr("World clocks")
                Keys.onPressed: event => {
                    if (event.modifiers !== Qt.AltModifier || (event.key !== Qt.Key_Up && event.key !== Qt.Key_Down)) return;
                    event.accepted = true;
                    if (!event.isAutoRepeat && currentItem) currentItem.shift(event.key === Qt.Key_Up ? -1 : 1);
                }
                Connections {
                    target: page.store
                    function onCityMoved(city) {
                        const next = page.store.cities.findIndex(c => c.city === city);
                        if (next < 0) return;
                        cityList.currentIndex = next;
                        cityList.positionViewAtIndex(next, ListView.Contain);
                    }
                }
                delegate: Rectangle {
                    id: cityRow
                    required property int index
                    readonly property var entry: page.cityEntries[index] ?? {}
                    readonly property bool focused: ListView.isCurrentItem && cityList.activeFocus
                    width: cityList.width
                    height: Sizes.cityRowHeight
                    radius: Style.rowRadius
                    color: focused ? Theme.accentTint(Style.fillSelected) : rowHover.hovered ? Theme.tint(Style.fillHover) : "transparent"
                    border.color: focused ? Theme.accent : "transparent"
                    border.width: Style.hairline
                    Accessible.role: Accessible.ListItem
                    Accessible.name: title.text + ", " + time.text + " " + period.text + ", " + detail.text
                    Accessible.selected: focused
                    HoverHandler { id: rowHover }
                    MouseArea {
                        anchors { left: parent.left; top: parent.top; bottom: parent.bottom; right: actions.left }
                        onClicked: cityRow.selectRow()
                    }
                    function selectRow() {
                        cityList.currentIndex = index;
                        cityList.forceActiveFocus();
                    }
                    function shift(delta) {
                        if (index + delta < 0 || index + delta >= cityList.count) return;
                        selectRow();
                        page.store.moveCity(entry.city, delta);
                    }

                    Column {
                        anchors.left: parent.left
                        anchors.right: actions.left
                        anchors.margins: Style.stepItem
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: Style.stepHair
                        Label {
                            id: title
                            width: parent.width
                            text: cityRow.entry.city || ""
                            font.pixelSize: page.compact ? Style.body : Style.subtitle
                            font.weight: Font.Medium
                        }
                        Label {
                            id: detail
                            width: parent.width
                            text: (cityRow.entry.dayShift ? cityRow.entry.dayLabel + " · " : "") + (cityRow.entry.diff || "")
                            font.pixelSize: Style.caption
                            dim: Style.textDim
                        }
                    }

                    Row {
                        id: actions
                        anchors.right: parent.right
                        anchors.rightMargin: Style.stepTight
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: page.compact ? Style.stepTight : Style.stepGroup
                        Row {
                            spacing: Style.stepTight
                            anchors.verticalCenter: parent.verticalCenter
                            Label {
                                id: time
                                text: cityRow.entry.hm || ""
                                font.pixelSize: page.compact ? Style.title : Style.display
                                font.weight: Font.Light
                            }
                            Label {
                                id: period
                                visible: text !== ""
                                text: cityRow.entry.ampm || ""
                                dim: Style.textDim
                                font.pixelSize: Style.micro
                                anchors.bottom: parent.bottom
                                anchors.bottomMargin: Style.stepTight
                            }
                        }
                        Row {
                            anchors.verticalCenter: parent.verticalCenter
                            Repeater {
                                model: [-1, 1, 0]
                                delegate: Pressable {
                                    id: control
                                    required property int modelData
                                    width: Style.space(page.compact ? 27 : 30)
                                    height: width
                                    radius: Style.slotRadius
                                    visible: !modelData || cityList.count > 1
                                    enabled: cityRow.index + modelData >= 0 && cityRow.index + modelData < cityList.count
                                    accessibleName: modelData === 0 ? Words.tr("Remove {city}", { city: cityRow.entry.city })
                                        : modelData < 0 ? Words.tr("Move {city} up", { city: cityRow.entry.city })
                                        : Words.tr("Move {city} down", { city: cityRow.entry.city })
                                    onClicked: {
                                        if (modelData) cityRow.shift(modelData);
                                        else page.store.removeCity(cityRow.entry.city);
                                    }
                                    Icon {
                                        anchors.centerIn: parent
                                        name: control.modelData ? "chevron" : "cross"
                                        rotation: 90 * control.modelData
                                        size: Style.iconSmall
                                        color: control.hovered ? Theme.accent : Theme.withAlpha(Theme.foreground, Style.textDim)
                                        opacity: control.enabled ? 1 : Style.signalOff
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        // ============================================================
        // MODE 2: PRECISION TIMER
        // ============================================================
        Column {
            visible: page.mode === "timer"
            anchors.centerIn: parent
            width: Math.min(parent.width, Sizes.columnMax)
            spacing: Style.stepRegion

            Dial {
                anchors.horizontalCenter: parent.horizontalCenter
                implicitWidth: page.wide ? Sizes.dialSizeWide : Sizes.dialSize
                implicitHeight: page.wide ? Sizes.dialSizeWide : Sizes.dialSize
                active: page.runningTimer !== null
                progress: page.runningTimer !== null ? (page.timerRemSec / page.timerTotalSec) : 1.0
                readout: page.runningTimer !== null ? page.formatDurSec(page.timerRemSec) : page.formatDurSec(page.presetMinutes * 60)
                subtext: page.runningTimer !== null
                    ? (page.runningTimer.text ? page.runningTimer.text : "Running in Core")
                    : "Ready"
            }

            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: Style.stepBlock

                Repeater {
                    model: [
                        { m: 1,  t: "1m" },
                        { m: 5,  t: "5m" },
                        { m: 10, t: "10m" },
                        { m: 15, t: "15m" },
                        { m: 25, t: "25m" },
                        { m: 45, t: "45m" },
                        { m: 60, t: "1h" }
                    ]
                    delegate: Text {
                        required property var modelData
                        readonly property bool sel: page.presetMinutes === modelData.m && page.runningTimer === null
                        text: modelData.t
                        color: sel ? Theme.accent : (preMa.containsMouse ? Theme.foreground : Theme.muted)
                        font.family: Style.monoFamily
                        font.pixelSize: Style.body
                        font.weight: sel ? 600 : 400
                        MouseArea {
                            id: preMa
                            anchors.fill: parent
                            anchors.margins: -6
                            hoverEnabled: true
                            onClicked: page.presetMinutes = modelData.m
                        }
                    }
                }
            }

            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: Style.stepGroup

                Rectangle {
                    width: Sizes.buttonHeight; height: Sizes.buttonHeight; radius: Style.rowRadius
                    color: minusMa.containsMouse ? Theme.tint(0.08) : Theme.tint(0.04)
                    border.width: Style.hairline; border.color: Theme.tint(0.08)
                    scale: minusMa.pressed && !Style.reduceMotion ? 0.97 : 1.0
                    Behavior on scale { NumberAnimation { duration: Style.quick; easing.type: Easing.OutCubic } }
                    Text { anchors.centerIn: parent; text: "−"; color: Theme.foreground; font.family: Style.monoFamily; font.pixelSize: Style.title }
                    MouseArea { id: minusMa; anchors.fill: parent; hoverEnabled: true; onClicked: page.presetMinutes = Math.max(1, page.presetMinutes - 1) }
                }

                Item {
                    width: Style.space(220); height: Sizes.buttonHeight
                    Rectangle {
                        anchors.bottom: parent.bottom
                        width: parent.width; height: Style.hairline
                        color: lblInput.activeFocus ? Theme.accent : Theme.tint(0.14)
                    }
                    TextInput {
                        id: lblInput
                        anchors.fill: parent
                        verticalAlignment: Text.AlignVCenter
                        horizontalAlignment: Text.AlignHCenter
                        text: page.timerLabel
                        onTextEdited: page.timerLabel = text
                        selectionColor: Theme.accentTint(Style.fillTileOn)
                        selectedTextColor: Theme.foreground
                        color: Theme.foreground
                        font.family: Style.uiFamily
                        font.pixelSize: Style.body
                        clip: true

                        Text {
                            anchors.fill: parent
                            verticalAlignment: Text.AlignVCenter
                            horizontalAlignment: Text.AlignHCenter
                            visible: lblInput.text === ""
                            text: "Label (optional)"
                            color: Theme.muted
                            font.family: Style.uiFamily
                            font.pixelSize: Style.body
                        }
                    }
                }

                Rectangle {
                    width: Sizes.buttonHeight; height: Sizes.buttonHeight; radius: Style.rowRadius
                    color: plusMa.containsMouse ? Theme.tint(0.08) : Theme.tint(0.04)
                    border.width: Style.hairline; border.color: Theme.tint(0.08)
                    scale: plusMa.pressed && !Style.reduceMotion ? 0.97 : 1.0
                    Behavior on scale { NumberAnimation { duration: Style.quick; easing.type: Easing.OutCubic } }
                    Text { anchors.centerIn: parent; text: "+"; color: Theme.foreground; font.family: Style.monoFamily; font.pixelSize: Style.title }
                    MouseArea { id: plusMa; anchors.fill: parent; hoverEnabled: true; onClicked: page.presetMinutes = Math.min(720, page.presetMinutes + 1) }
                }
            }

            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                height: Sizes.buttonHeight
                width: Style.space(180)
                radius: height / 2
                color: page.runningTimer === null ? Theme.accentTint(0.16) : Theme.tint(0.05)
                border.width: Style.hairline
                border.color: page.runningTimer === null ? Theme.accentTint(0.45) : Theme.tint(0.12)
                scale: tmrBtnMa.pressed && !Style.reduceMotion ? 0.97 : 1.0
                Behavior on scale { NumberAnimation { duration: Style.quick; easing.type: Easing.OutCubic } }

                Text {
                    anchors.centerIn: parent
                    text: page.runningTimer === null ? ("Start " + page.presetMinutes + " min") : "Stop timer"
                    color: page.runningTimer === null ? Theme.accent : Theme.danger
                    font.family: Style.uiFamily
                    font.pixelSize: Style.body
                    font.weight: 500
                }
                MouseArea {
                    id: tmrBtnMa
                    anchors.fill: parent
                    onClicked: {
                        if (page.runningTimer === null) {
                            page.store.startTimer(page.presetMinutes * 60, page.timerLabel);
                        } else {
                            page.store.stopTimers();
                        }
                    }
                }
            }
        }

        // ============================================================
        // MODE 3: CHRONOMETER / STOPWATCH
        // ============================================================
        Column {
            visible: page.mode === "stopwatch"
            anchors.centerIn: parent
            width: Math.min(parent.width, Sizes.columnMax)
            spacing: Style.stepRegion

            Dial {
                anchors.horizontalCenter: parent.horizontalCenter
                implicitWidth: page.wide ? Sizes.dialSizeWide : Sizes.dialSize
                implicitHeight: page.wide ? Sizes.dialSizeWide : Sizes.dialSize
                active: page.swRunning
                progress: (page.swElapsedMs % 60000) / 60000.0
                readout: page.formatSwMs(page.swElapsedMs)
                subtext: page.swRunning ? "L for lap" : (page.swElapsedMs > 0 ? "Paused · R to reset" : "Space to start")
            }

            Row {
                id: stopwatchActions
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: Style.stepGroup
                readonly property int room: Math.max(0, parent.width - 2 * spacing)
                readonly property int secondaryWidth: Math.min(Style.space(88), Math.floor(room / 3))
                readonly property int primaryWidth: Math.min(Style.space(128), room - 2 * secondaryWidth)

                Rectangle {
                    height: Sizes.buttonHeight; width: stopwatchActions.primaryWidth; radius: height / 2
                    color: page.swRunning ? Theme.tint(0.06) : Theme.accentTint(0.16)
                    border.width: Style.hairline
                    border.color: page.swRunning ? Theme.tint(0.14) : Theme.accentTint(0.45)
                    scale: swStartMa.pressed && !Style.reduceMotion ? 0.97 : 1.0
                    Behavior on scale { NumberAnimation { duration: Style.quick; easing.type: Easing.OutCubic } }

                    Text {
                        id: swStartLabel
                        anchors.centerIn: parent
                        text: page.swRunning ? "Pause" : (page.swElapsedMs > 0 ? "Resume" : "Start")
                        color: page.swRunning ? Theme.foreground : Theme.accent
                        font.family: Style.uiFamily
                        font.pixelSize: Style.body
                        font.weight: 500
                    }
                    Accessible.role: Accessible.Button
                    Accessible.name: swStartLabel.text
                    Accessible.onPressAction: if (enabled) page.toggleStopwatch()
                    MouseArea { id: swStartMa; anchors.fill: parent; onClicked: page.toggleStopwatch() }
                }

                Rectangle {
                    height: Sizes.buttonHeight; width: stopwatchActions.secondaryWidth; radius: height / 2
                    color: Theme.tint(0.04)
                    border.width: Style.hairline; border.color: Theme.tint(0.08)
                    enabled: page.swRunning
                    opacity: enabled ? 1.0 : 0.35
                    scale: swLapMa.pressed && !Style.reduceMotion ? 0.97 : 1.0
                    Behavior on scale { NumberAnimation { duration: Style.quick; easing.type: Easing.OutCubic } }

                    Text {
                        id: swLapLabel
                        anchors.centerIn: parent
                        text: "Lap"
                        color: Theme.foreground
                        font.family: Style.uiFamily
                        font.pixelSize: Style.body
                    }
                    Accessible.role: Accessible.Button
                    Accessible.name: swLapLabel.text
                    Accessible.onPressAction: if (enabled) page.lapStopwatch()
                    MouseArea { id: swLapMa; anchors.fill: parent; onClicked: page.lapStopwatch() }
                }

                Rectangle {
                    height: Sizes.buttonHeight; width: stopwatchActions.secondaryWidth; radius: height / 2
                    color: "transparent"
                    enabled: page.swElapsedMs > 0 && !page.swRunning
                    opacity: enabled ? 1.0 : 0.35
                    scale: swResetMa.pressed && !Style.reduceMotion ? 0.97 : 1.0
                    Behavior on scale { NumberAnimation { duration: Style.quick; easing.type: Easing.OutCubic } }

                    Text {
                        id: swResetLabel
                        anchors.centerIn: parent
                        text: "Reset"
                        color: Theme.tint(Style.textDim)
                        font.family: Style.uiFamily
                        font.pixelSize: Style.body
                    }
                    Accessible.role: Accessible.Button
                    Accessible.name: swResetLabel.text
                    Accessible.onPressAction: if (enabled) page.resetStopwatch()
                    MouseArea { id: swResetMa; anchors.fill: parent; onClicked: page.resetStopwatch() }
                }
            }

            ListView {
                visible: page.swLaps.length > 0
                width: parent.width
                height: Math.min(Style.space(180), page.swLaps.length * Sizes.lapRowHeight)
                model: page.swLaps
                clip: true
                delegate: Item {
                    required property var modelData
                    width: ListView.view.width
                    height: Sizes.lapRowHeight

                    Rectangle {
                        anchors.top: parent.top
                        width: parent.width; height: Style.hairline
                        color: Theme.tint(0.08)
                    }
                    Text {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Lap " + modelData.num
                        color: Theme.muted
                        font.family: Style.monoFamily
                        font.pixelSize: Style.caption
                    }
                    Text {
                        anchors.centerIn: parent
                        text: "+" + page.formatSwMs(modelData.splitMs)
                        color: Theme.accent
                        font.family: Style.monoFamily
                        font.pixelSize: Style.body
                    }
                    Text {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        text: page.formatSwMs(modelData.totalMs)
                        color: Theme.foreground
                        font.family: Style.monoFamily
                        font.pixelSize: Style.body
                    }
                }
            }
        }
    }
}
