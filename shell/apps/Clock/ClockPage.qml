// Clock: the time here, large; the world lit as it is at that moment, with the cities you keep on it; the
// cities' own times under it. Dragging the map moves the hour for all of it. A timer that is Takumi's own
// (it runs in the Core too), a stopwatch and the weather are the other pages, named in the window's bar with
// 12- or 24-hour at its right (clock.qml).
import QtQuick
import Quickshell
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
    // The timer's and the stopwatch's dial: as much of <room> as it can have, no larger than its size and no smaller
    // than its least (shorter than that, the page scrolls)
    function dialFor(room) { return Math.max(Sizes.dialLeast, Math.min(wide ? Sizes.dialSizeWide : Sizes.dialSize, Math.floor(room))); }
    // A window too short for the dial over what is under it, and wide enough, has them side by side
    readonly property int controlsLeast: Style.space(220)
    function besideDial(stage, under) {
        return stage.height < Sizes.dialLeast + under && stage.width >= Sizes.dialLeast + Style.stepRegionWide + controlsLeast;
    }
    function dialIn(stage, side, under) {
        return side ? dialFor(Math.min(stage.height, stage.width - Style.stepRegionWide - controlsLeast)) : dialFor(stage.height - under);
    }
    // Secondary words: the theme's dim ink, fitted to read at 4.5:1 (Style.textDim), never the muted grey.
    readonly property color dimInk: Theme.withAlpha(Theme.foreground, Style.textDim)

    // A city typed in the field: the field keeps it until the city is added, so a miss can be corrected.
    function addTyped() {
        if (cityQuery.trim() !== "") store.addCity(cityQuery);
    }
    Connections {
        target: page.store
        function onCityAdded(city) { page.cityQuery = ""; }
    }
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
            var hours = Words.figure(Math.round(Math.abs(far.gap) / 360) / 10);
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
            // cities.py places each city: the table's own place for it, else its zone's city in zone.tab.
            var at = (c.lat !== undefined ? c : null) || World.findCoords(c.city, "") || World.findCoords("", c.zone);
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

    // The catalogue's cities that match, without those listed or the one you are in.
    readonly property var suggestedCities: store.suggest(cityQuery, (store.cities || []).concat([{ city: store.localCity }]))

    readonly property var runningTimer: {
        var list = store.activeTimers || [];
        for (var i = 0; i < list.length; i++) {
            if (list[i].at > store.nowSec) return list[i];
        }
        return null;
    }
    readonly property var runningTimers: (store.activeTimers || []).filter(t => t.at > store.nowSec).sort((a, b) => a.at - b.at)
    readonly property int timerRemSec: runningTimer ? Math.max(0, runningTimer.at - store.nowSec) : 0
    readonly property int timerTotalSec: runningTimer ? Math.max(1, runningTimer.at - (runningTimer.made || (runningTimer.at - 60))) : (presetMinutes * 60)

    function formatScrubBadge(mins) {
        if (mins === 0) return "";
        var sign = mins > 0 ? "+" : "−";
        var abs = Math.abs(mins);
        var h = Math.floor(abs / 60);
        var m = abs % 60;
        if (h > 0 && m > 0) return sign + Words.tr("{h} h {m} min", { h: h, m: m });
        if (h > 0) return sign + Words.tr("{n} h", { n: h });
        return sign + Words.tr("{n} min", { n: m });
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
        return pad(mins) + ":" + pad(secs) + Words.figure("." + pad(cs));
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
            if (cityList.dragFrom >= 0) { cityList.cancelDrag(); event.accepted = true; return; }
            if (page.choosingFace) { page.choosingFace = false; faceToggle.forceActiveFocus(); event.accepted = true; return; }
            if (page.addingCity) { page.addingCity = false; page.cityQuery = ""; event.accepted = true; return; }
            if (page.scrubMinutes !== 0) { page.scrubMinutes = 0; event.accepted = true; return; }
            // A stopwatch holding a time is never lost to Escape: it shows its page, and Ctrl+W still closes.
            if (page.swRunning || page.swAccumMs > 0 || page.swLaps.length > 0) {
                if (page.mode !== "stopwatch") page.mode = "stopwatch";
                event.accepted = true; return;
            }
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

    // A page of one column: centred while it fits; in a shorter window it starts at the top and scrolls,
    // so nothing on it is cut off.
    component Stage: Item {
        id: stage
        default property alias content: holder.data
        property real offset: 0
        readonly property real room: Math.max(0, holder.childrenRect.height - height)
        onRoomChanged: offset = Math.min(offset, room)
        clip: true
        Item {
            id: holder
            width: stage.width
            height: childrenRect.height
            y: stage.room > 0 ? -stage.offset : Math.round((stage.height - height) / 2)
        }
        Travel { at: stage.offset; room: stage.room; onMoved: to => stage.offset = to }
        Follow { inside: holder; at: stage.offset; room: stage.room; onMoved: to => stage.offset = to }
        Fades { view: stage; above: stage.offset; below: stage.room - stage.offset }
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

        // The weather: what changes next, 24 hours drawn, ten days and the measures (WeatherPage.qml)
        WeatherPage {
            visible: page.mode === "weather"
            active: page.mode === "weather"
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            anchors.bottomMargin: -frame.inset     // it scrolls to the window's own edge
            foot: frame.inset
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
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom

            // With the room for it, the map stands beside the time here instead of under it, so the cities have the rest
            // of the window: a short screen shows them all.
            readonly property bool beside: width >= Sizes.besideAbove
            readonly property int mapWidth: Math.min(Sizes.mapBeside, Math.round(width * 0.58))

            Column {
                id: topBlock
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                spacing: Style.stepBlock

                // The time here; the clock on the lock screen; the hour the map was dragged to, and adding a city.
                Item {
                    width: parent.width
                    id: hero
                    height: worldPage.beside ? Math.max(heroCol.implicitHeight, map.visible ? map.height : 0) : heroCol.implicitHeight

                    Column {
                        id: heroCol
                        anchors.left: parent.left
                        spacing: Style.stepSnug

                        Row {
                            spacing: Style.stepSnug

                            Text {
                                id: heroTime
                                text: page.localInfo.hm
                                leftPadding: -Math.round(size * 0.05)   // a figure's own air at its left: its ink stands on the edge
                                color: Theme.foreground
                                font.family: Style.uiFamily
                                readonly property int size: page.compact ? Style.space(44) : page.wide ? Sizes.heroClockWide : Sizes.heroClock
                                font.pixelSize: size
                                font.weight: Font.Normal
                                font.letterSpacing: size * Style.displayTracking
                                font.features: { "tnum": 1 }
                            }
                            Column {
                                anchors.bottom: parent.bottom
                                anchors.bottomMargin: Style.stepGroup
                                spacing: Style.stepHair

                                Text {
                                    visible: page.scrubMinutes === 0
                                    text: page.localInfo.secs
                                    color: page.dimInk
                                    font.family: Style.monoFamily
                                    font.pixelSize: Style.title
                                    font.weight: Font.Normal
                                }
                                Text {
                                    visible: page.localInfo.ampm !== ""
                                    text: page.localInfo.ampm
                                    color: page.dimInk
                                    font.family: Style.monoFamily
                                    font.pixelSize: Style.micro
                                    font.weight: Font.Medium
                                }
                            }
                        }

                        // Where, the day, and how far from UTC: one line, or two beside the map.
                        Grid {
                            columns: worldPage.beside ? 1 : 3
                            columnSpacing: Style.stepItem
                            rowSpacing: Style.stepHair
                            Text {
                                text: page.store.localCity
                                width: Math.min(implicitWidth, hero.width * 0.42)
                                elide: Text.ElideRight
                                color: Theme.foreground
                                font.family: Style.uiFamily
                                font.pixelSize: Style.body
                                font.weight: Font.Medium
                            }
                            Text {
                                visible: !page.compact
                                text: (worldPage.beside ? "" : "·  ") + page.store.formatDateLine(page.viewEpoch, page.store.localOffset)
                                color: page.dimInk
                                font.family: Style.uiFamily
                                font.pixelSize: Style.body
                            }
                            Text {
                                visible: hero.width > Style.space(550)
                                text: (worldPage.beside ? "" : "·  ") + page.store.formatUtcOffset(page.store.localOffset)
                                color: page.dimInk
                                font.family: Style.monoFamily
                                font.pixelSize: Style.caption
                            }
                        }
                    }

                    AppAction {
                        id: faceToggle
                        objectName: "lockClockButton"
                        flat: true
                        visible: !page.addingCity && page.scrubMinutes === 0
                        // Its words end where the page's do (its light reaches past them); beside the map, its mark stands
                        // on the left edge, at the map's foot.
                        x: worldPage.beside ? -(height - Style.iconSmall) / 2 : parent.width - width + Style.stepItem
                        y: worldPage.beside ? parent.height - height + (height - Style.iconSmall) / 2 : 0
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
                            color: page.choosingFace ? Theme.accentText : Theme.foreground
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
                        parent: worldPage.beside ? listHead : hero
                        anchors.right: parent.right
                        anchors.rightMargin: -Style.stepItem   // the words on the edge, their light past it
                        anchors.bottom: worldPage.beside ? undefined : parent.bottom
                        anchors.verticalCenter: worldPage.beside ? parent.verticalCenter : undefined
                        spacing: Style.stepSnug

                        // The hour moved by dragging the map: how far, and Now to come back.
                        AppAction {
                            visible: page.scrubMinutes !== 0
                            anchors.right: parent.right
                            flat: true
                            height: Style.space(28)
                            width: scrubWords.implicitWidth + Style.stepItem * 2
                            accessibleName: Words.tr("Back to now")
                            onClicked: page.scrubMinutes = 0
                            Label {
                                id: scrubWords
                                anchors.centerIn: parent
                                text: page.formatScrubBadge(page.scrubMinutes) + " · " + Words.tr("Now")
                                color: Theme.accentText
                                font.family: Style.monoFamily
                                font.pixelSize: Style.caption
                            }
                        }

                        // With no cities yet, the action stands beside the empty line under the map instead.
                        AppAction {
                            id: addToggle
                            visible: page.addingCity || page.cityEntries.length > 0
                            anchors.right: parent.right
                            flat: true
                            height: Style.space(28)
                            width: addToggleWords.implicitWidth + Style.stepItem * 2
                            accessibleName: addToggleWords.text
                            selected: page.addingCity
                            onClicked: {
                                page.choosingFace = false; page.addingCity = !page.addingCity;
                                if (page.addingCity) cityInput.take();
                                else page.cityQuery = "";
                            }
                            Label {
                                id: addToggleWords
                                anchors.centerIn: parent
                                text: page.addingCity ? Words.tr("Done") : Words.tr("+ Add city")
                                font.pixelSize: Style.caption
                                dim: page.addingCity || addToggle.hovered ? 1 : Style.textDim
                            }
                        }
                    }
                }

                // The cities in a sentence: how many, and in how many of them it is night at the hour shown. Beside the
                // map it heads the list, with adding a city at its end.
                Item {
                    id: listHead
                    visible: !page.choosingFace && (page.cityEntries.length > 0 || page.addingCity || page.scrubMinutes !== 0)
                    width: parent.width
                    height: worldPage.beside ? Style.space(28) : summary.implicitHeight
                    Label {
                        id: summary
                        visible: page.cityEntries.length > 0
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - (worldPage.beside ? Style.space(140) : 0)
                        dim: Style.textDim
                        text: cityList.activeFocus && cityList.count > 1
                            ? Words.tr("Move a city with Alt + ↑ or ↓") : page.citiesSaid()
                    }
                }

                LockStyles {
                    id: styles
                    previewTime: page.localInfo.hm
                    width: parent.width
                    visible: page.choosingFace
                    onFinished: { page.choosingFace = false; faceToggle.forceActiveFocus(); }
                }
                // Under the sentence, the map's own room (it stands beside the time instead when there is the width).
                Item {
                    id: mapPlace
                    visible: map.visible && !worldPage.beside
                    width: parent.width
                    height: map.height
                }

                // Adding a city: a field, and the catalogue's cities that match under it
                Column {
                    visible: page.addingCity
                    width: parent.width
                    spacing: Style.stepItem

                    Item {
                        width: parent.width
                        height: cityInput.height
                        // It keeps what was typed until the city is added (ClockModel.cityAdded), so a name that is
                        // not found can be corrected rather than typed again.
                        TypeBox {
                            id: cityInput
                            anchors { left: parent.left; right: addConfirm.left; rightMargin: Style.stepItem }
                            hint: Words.tr("A city, or a zone like America/Chicago")
                            text: page.cityQuery
                            onEdited: page.cityQuery = text
                            onAccepted: page.addTyped()
                        }
                        AppAction {
                            id: addConfirm
                            anchors.right: parent.right
                            height: parent.height
                            width: addWords.implicitWidth + Style.stepBlock * 2
                            enabled: page.cityQuery.trim() !== ""
                            accessibleName: addWords.text
                            onClicked: page.addTyped()
                            Label { id: addWords; anchors.centerIn: parent; text: Words.tr("Add"); color: addConfirm.ink }
                        }
                    }

                    Flow {
                        width: parent.width
                        spacing: Style.stepTight

                        Repeater {
                            model: page.suggestedCities
                            delegate: AppAction {
                                id: suggestion
                                required property var modelData
                                flat: true
                                height: Style.space(28)
                                width: suggestionWords.implicitWidth + Style.stepItem * 2
                                accessibleName: Words.tr("Add {city}", { city: modelData.city })
                                onClicked: page.store.addCity(modelData.city, modelData.zone, modelData)
                                Label {
                                    id: suggestionWords
                                    anchors.centerIn: parent
                                    text: "+ " + suggestion.modelData.city + (suggestion.modelData.country ? "  " + suggestion.modelData.country : "")
                                    font.pixelSize: Style.caption
                                    dim: suggestion.hovered || suggestion.activeFocus ? 1 : Style.textDim
                                }
                            }
                        }
                    }
                }
            }

            // Placed over the column rather than handed between two parents: a Canvas given a new parent is not painted.
            TerminatorMap {
                id: map
                // Keep the map in proportion and reserve two rows for the list, three once there are three.
                readonly property real room: worldPage.height - heroCol.implicitHeight - summary.height
                    - 4 * Style.stepBlock - Math.min(3, Math.max(2, page.cityEntries.length)) * Sizes.cityRowHeight
                visible: !page.choosingFace && !page.addingCity && width >= Style.space(228)
                x: Math.round(worldPage.beside ? parent.width - width : (parent.width - width) / 2)
                y: worldPage.beside ? 0 : topBlock.y + mapPlace.y
                width: worldPage.beside ? worldPage.mapWidth : Math.max(0, Math.min(parent.width, room * 360 / (north - south)))
                height: Math.round(width * (north - south) / 360)
                epochSec: page.viewEpoch
                scrubMinutes: page.scrubMinutes
                homeCity: page.store.localCity
                home: World.findCoords(page.store.localCity, page.store.localZone) || page.store.homePlace
                cities: page.cityEntries.filter(c => c.lat !== undefined).map(c => ({ city: c.city, lat: c.lat, lon: c.lon,
                    label: c.city + "  " + c.hm + (c.ampm ? " " + c.ampm : "") }))
                onScrubChanged: mins => page.scrubMinutes = mins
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
                    dim: Style.textDim
                    wrapMode: Text.WordWrap
                    font.weight: Font.Normal
                }
                Pressable {
                    keyboard: true
                    width: addFirstWords.implicitWidth + Style.stepGroup * 2
                    height: Sizes.chipHeight
                    radius: Math.min(height / 2, Style.buttonRadius)
                    raised: true
                    accessibleName: addFirstWords.text
                    onClicked: { page.addingCity = true; cityInput.take(); }
                    Label {
                        id: addFirstWords
                        anchors.centerIn: parent
                        text: Words.tr("Add a city")
                        font.pixelSize: Style.caption
                    }
                }
            }

            // The cities, in your order. A city moves with Alt+↑ or ↓ on its row, its up and down buttons, or by
            // the handle that shows at its left under the pointer: the row lifts and follows the pointer, the
            // others make room (Style.swap; with Reduce Motion they step at once), and where it is let go is saved
            // (cities.py place). The keys move it at once: motion on a key reads as lag. Your own city is the large
            // one above the map and stays first; this list is the others.
            ListView {
                id: cityList
                objectName: "worldClocks"
                // Room for the focus ring round the first and last rows, inside the clip (Parts/FocusRing.qml).
                readonly property int room: Style.focusGap
                anchors.top: topBlock.bottom
                anchors.topMargin: Style.stepBlock - room
                anchors.left: parent.left
                anchors.leftMargin: -room - overhang
                anchors.right: parent.right
                anchors.rightMargin: -room - Style.stepItem
                anchors.bottom: parent.bottom
                anchors.bottomMargin: -frame.inset        // to the window's edge: a row cut there has more under it
                topMargin: room
                bottomMargin: room + frame.inset
                leftMargin: room
                rightMargin: room
                // A row's light, and the handle that moves it, stand in the page's margin: the cities' names are on its edge.
                readonly property int overhang: Math.min(Style.stepRegion, frame.inset - room)
                // Time and offsets are row data, not the model. Replacing the model
                // every second discards focus, pointer presses and scroll position.
                model: page.cityEntries.length
                clip: true
                activeFocusOnTab: count > 0
                keyNavigationEnabled: true
                boundsBehavior: Flickable.StopAtBounds
                Fades { view: cityList }
                Follow { id: cityFollow; view: cityList }
                highlightFollowsCurrentItem: false
                onCurrentIndexChanged: if (dragFrom < 0) cityFollow.row(currentIndex)
                interactive: dragFrom < 0
                Accessible.role: Accessible.List
                Accessible.name: Words.tr("World clocks")
                Keys.onPressed: event => {
                    if (event.key === Qt.Key_Delete && event.modifiers === Qt.NoModifier) {
                        event.accepted = true;
                        if (!event.isAutoRepeat && currentItem && dragFrom < 0) page.store.removeCity(currentItem.entry.city);
                        return;
                    }
                    if (event.modifiers !== Qt.AltModifier || (event.key !== Qt.Key_Up && event.key !== Qt.Key_Down)) return;
                    event.accepted = true;
                    if (!event.isAutoRepeat && currentItem && dragFrom < 0) currentItem.shift(event.key === Qt.Key_Up ? -1 : 1);
                }
                Connections {
                    target: page.store
                    function onCityMoved(city) {
                        const next = page.store.cities.findIndex(c => c.city === city);
                        if (next < 0) return;
                        cityList.currentIndex = next;
                        cityFollow.row(next);
                    }
                    // The new order arrived (or was refused): the rows read their cities in place, so letting go of
                    // the offsets in the same moment moves nothing on screen.
                    function onAnswered(action) { if (action === "place" && cityList.saving) cityList.release(); }
                }

                // A city being moved: the row it was (dragFrom), where it would land (dragTo), and how far it has
                // moved, in the list's content. sliding lets the rows glide to their offsets; release() turns it off
                // first, so the offsets let go at once.
                property int dragFrom: -1
                property int dragTo: -1
                property real dragDelta: 0
                property bool sliding: false
                property bool settling: false      // let go: the row glides into its place, then the order is saved
                property bool saving: false        // saved; the rows hold their places until cities.py answers
                property real pressAt: 0           // where the pointer took the row, in the content
                property real pointerY: 0          // the pointer, in the list's own coordinates
                readonly property int step: Sizes.cityRowHeight
                onCountChanged: if (dragFrom >= 0 && !saving) release()

                function grab(i, y) {
                    if (dragFrom >= 0 || count < 2) return;
                    currentIndex = i;
                    pressAt = y + contentY;
                    pointerY = y;
                    dragDelta = 0;
                    dragTo = i;
                    sliding = true;
                    settling = false;
                    dragFrom = i;
                }
                function follow(y) {
                    if (dragFrom < 0 || settling) return;
                    pointerY = y;
                    place();
                }
                function place() {
                    const d = pointerY + contentY - pressAt;
                    dragDelta = Math.max(-dragFrom * step, Math.min((count - 1 - dragFrom) * step, d));
                    dragTo = Math.max(0, Math.min(count - 1, Math.round(dragFrom + dragDelta / step)));
                }
                function letGo() {
                    if (dragFrom < 0 || settling) return;
                    settling = true;
                    dragDelta = (dragTo - dragFrom) * step;
                    landing.restart();
                }
                // Esc, or the pointer taken away: the row goes back where it was and nothing is saved.
                function cancelDrag() {
                    if (dragFrom < 0 || settling) return;
                    dragTo = dragFrom;
                    letGo();
                }
                // A press on a row's up or down button: the same glide, a place at a time.
                function slideBy(i, delta) {
                    if (dragFrom >= 0 || i + delta < 0 || i + delta >= count) return;
                    currentIndex = i;
                    dragDelta = 0;
                    dragTo = i + delta;
                    sliding = true;
                    settling = true;
                    dragFrom = i;
                    dragDelta = delta * step;
                    landing.restart();
                }
                function release() {
                    landing.stop();
                    sliding = false;
                    settling = false;
                    saving = false;
                    dragFrom = -1;
                    dragTo = -1;
                    dragDelta = 0;
                }
                Timer {
                    id: landing
                    interval: Style.swap
                    onTriggered: {
                        const c = page.cityEntries[cityList.dragFrom];
                        if (!c || cityList.dragTo === cityList.dragFrom) { cityList.release(); return; }
                        cityList.saving = true;
                        page.store.placeCity(c.city, cityList.dragTo);
                    }
                }
                // Held near the list's top or bottom edge, the list scrolls under the row.
                Timer {
                    interval: 16
                    repeat: true
                    running: cityList.dragFrom >= 0 && !cityList.settling
                        && (cityList.pointerY < Style.fadeEdge || cityList.pointerY > cityList.height - Style.fadeEdge)
                    onTriggered: {
                        const top = cityList.originY - cityList.topMargin;
                        const bottom = cityList.originY + cityList.contentHeight + cityList.bottomMargin - cityList.height;
                        if (bottom <= top) return;
                        const by = cityList.pointerY < Style.fadeEdge ? -Style.space(6) : Style.space(6);
                        cityList.contentY = Math.max(top, Math.min(bottom, cityList.contentY + by));
                        cityList.place();
                    }
                }

                delegate: Rectangle {
                    id: cityRow
                    required property int index
                    readonly property var entry: page.cityEntries[index] ?? {}
                    readonly property bool focused: ListView.isCurrentItem && cityList.activeFocus
                    readonly property bool lifted: cityList.dragFrom === index
                    // Where the row is drawn, from its place: the one moving follows the pointer, the ones it passes
                    // step a row the other way. The layout never changes until the new order is in.
                    readonly property real offset: {
                        const f = cityList.dragFrom, t = cityList.dragTo;
                        if (f < 0) return 0;
                        if (index === f) return cityList.dragDelta;
                        if (f < t && index > f && index <= t) return -height;
                        if (t < f && index >= t && index < f) return height;
                        return 0;
                    }
                    property real slide: offset
                    Behavior on slide {
                        enabled: cityList.sliding && (!cityRow.lifted || cityList.settling)
                        NumberAnimation { duration: Style.swap; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.easeOut }
                    }
                    transform: Translate { y: cityRow.slide }
                    z: lifted ? 2 : 0
                    width: cityList.width - cityList.room * 2
                    height: Sizes.cityRowHeight
                    radius: Style.rowRadius
                    // Lifted: the surface a menu sits on, its hairline and the lightest shadow; nothing heavier.
                    color: lifted ? Theme.surface : rowHover.hovered && cityList.dragFrom < 0 ? Theme.tint(Style.fillHover) : "transparent"
                    border.color: lifted ? Theme.tint(Style.lineHair) : "transparent"
                    border.width: Style.hairline
                    Elevation { visible: cityRow.lifted; anchors.fill: parent; radius: parent.radius; level: 2; z: -1 }
                    FocusRing { shown: cityRow.focused }
                    Accessible.role: Accessible.ListItem
                    Accessible.name: title.text + ", " + time.text + " " + period.text + ", " + detail.text
                    Accessible.description: cityList.count > 1 ? Words.tr("Move a city with Alt + ↑ or ↓") : ""
                    Accessible.selected: focused
                    HoverHandler { id: rowHover }
                    MouseArea {
                        anchors { left: grip.right; top: parent.top; bottom: parent.bottom; right: parent.right }
                        onClicked: cityRow.selectRow()
                    }
                    function selectRow() {
                        cityList.currentIndex = index;
                        cityList.forceActiveFocus();
                    }
                    // The keys: at once.
                    function shift(delta) {
                        if (index + delta < 0 || index + delta >= cityList.count) return;
                        selectRow();
                        page.store.moveCity(entry.city, delta);
                    }

                    // The handle: six dots, shown on the row in use (the pointer's, or the one pressed). Taking it lifts the row.
                    Item {
                        id: grip
                        readonly property bool shown: cityList.count > 1
                        anchors { left: parent.left; top: parent.top; bottom: parent.bottom }
                        width: cityList.overhang
                        Accessible.ignored: true
                        Grid {
                            visible: grip.shown
                            anchors.centerIn: parent
                            columns: 2
                            spacing: Style.space(3)
                            opacity: ((rowHover.hovered || cityRow.focused) && cityList.dragFrom < 0) || cityRow.lifted ? 1 : 0
                            Behavior on opacity { NumberAnimation { duration: Style.fade } }
                            Repeater {
                                model: 6
                                Rectangle {
                                    width: Style.space(3); height: width; radius: width / 2
                                    color: gripArea.containsMouse || cityRow.lifted ? Theme.foreground : page.dimInk
                                }
                            }
                        }
                        MouseArea {
                            id: gripArea
                            enabled: grip.shown
                            anchors.fill: parent
                            hoverEnabled: true
                            preventStealing: true
                            cursorShape: cityRow.lifted ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                            onPressed: mouse => cityList.grab(cityRow.index, mapToItem(cityList, mouse.x, mouse.y).y)
                            onPositionChanged: mouse => { if (pressed) cityList.follow(mapToItem(cityList, mouse.x, mouse.y).y); }
                            onReleased: cityList.letGo()
                            onCanceled: cityList.cancelDrag()
                        }
                    }

                    Column {
                        anchors.left: grip.right
                        anchors.right: actions.left
                        anchors.rightMargin: Style.stepItem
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

                    // The time ends on the page's edge. What can be done with the city stands before it while the pointer is
                    // on the row, or the row is the one the keys (or a finger) chose; at rest the list is only times.
                    Row {
                        id: actions
                        anchors.right: parent.right
                        anchors.rightMargin: Style.stepItem
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: page.compact ? Style.stepTight : Style.stepGroup
                        Row {
                            id: controls
                            readonly property bool offered: rowHover.hovered || cityRow.focused
                            anchors.verticalCenter: parent.verticalCenter
                            opacity: offered ? 1 : 0
                            Behavior on opacity { NumberAnimation { duration: Style.fade } }
                            Repeater {
                                model: [-1, 1, 0]
                                delegate: Pressable {   // keys: Alt+Up and Alt+Down move the city, Delete takes it off
                                    id: control
                                    required property int modelData
                                    width: Style.space(page.compact ? 27 : 30)
                                    height: width
                                    radius: Style.slotRadius
                                    visible: !modelData || cityList.count > 1
                                    enabled: controls.offered && cityRow.index + modelData >= 0 && cityRow.index + modelData < cityList.count
                                    accessibleName: modelData === 0 ? Words.tr("Remove {city}", { city: cityRow.entry.city })
                                        : modelData < 0 ? Words.tr("Move earlier") : Words.tr("Move later")
                                    onClicked: {
                                        if (modelData) { cityRow.selectRow(); cityList.slideBy(cityRow.index, modelData); }
                                        else page.store.removeCity(cityRow.entry.city);
                                    }
                                    Icon {
                                        anchors.centerIn: parent
                                        name: control.modelData ? "chevron" : "cross"
                                        rotation: 90 * control.modelData
                                        size: Style.iconSmall
                                        color: control.hovered ? Theme.foreground : Theme.withAlpha(Theme.foreground, Style.textDim)
                                        // The software renderer draws a Shape of a row cut off by the list's edge outside
                                        // the list: hide it there.
                                        opacity: (control.enabled ? 1 : Style.textFaint)
                                            * (GraphicsInfo.api !== GraphicsInfo.Software || Style.insideViewport(this) ? 1 : 0)
                                    }
                                }
                            }
                        }
                        Row {
                            spacing: Style.stepTight
                            anchors.verticalCenter: parent.verticalCenter
                            Label {
                                id: time
                                text: cityRow.entry.hm || ""
                                font.pixelSize: page.compact ? Style.title : Style.display
                                font.weight: Font.Normal
                            }
                            Label {
                                id: period
                                visible: text !== ""
                                text: cityRow.entry.ampm || ""
                                width: Math.max(implicitWidth, Style.space(20))   // AM and PM as wide, so the figures end on one line
                                dim: Style.textDim
                                font.pixelSize: Style.micro
                                anchors.baseline: time.baseline
                            }
                        }
                    }
                }
            }
        }

        // ============================================================
        // MODE 2: TIMER, Takumi's own (takumi timer): it rings in the Core too
        // ============================================================
        Stage {
            id: timerStage
            visible: page.mode === "timer"
            anchors.fill: parent
            Grid {
                id: timerPage
                anchors.horizontalCenter: parent.horizontalCenter
                // While one runs, what would start another waits: the presets, the length and the label rest, and
                // each running timer is listed with its own Stop.
                readonly property bool idle: page.runningTimer === null
                // What is under the dial when they stand one above the other
                readonly property real under: idle ? minutesRow.height + Sizes.buttonHeight + Style.stepRegion * 2
                                                   : running.height + Style.stepRegion
                readonly property bool side: page.besideDial(timerStage, under)
                columns: side ? 2 : 1
                rowSpacing: Style.stepRegion
                columnSpacing: Style.stepRegionWide
                horizontalItemAlignment: Grid.AlignHCenter
                verticalItemAlignment: Grid.AlignVCenter

                Dial {
                    id: timerDial
                    implicitWidth: page.dialIn(timerStage, timerPage.side, timerPage.under)
                    implicitHeight: implicitWidth
                    active: !timerPage.idle
                    progress: !timerPage.idle ? (page.timerRemSec / page.timerTotalSec) : 1.0
                    readout: !timerPage.idle ? page.formatDurSec(page.timerRemSec) : page.formatDurSec(page.presetMinutes * 60)
                    subtext: !timerPage.idle
                        ? (page.runningTimer.text ? page.runningTimer.text : Words.tr("Rings in the Core too"))
                        : Words.tr("Ready")
                }

                Column {
                    id: timerControls
                    width: timerPage.side ? Math.min(Style.space(320), timerStage.width - timerDial.width - timerPage.columnSpacing)
                                          : Math.min(timerStage.width, Sizes.columnMax)
                    // Beside the dial, the groups close up as far as the default gap to stay whole in a short window
                    spacing: !timerPage.side ? Style.stepRegion
                           : Math.max(Style.stepItem, Math.min(Style.stepGroup, timerStage.height - presets.height - Sizes.buttonHeight))

                    // While one runs, what would start another is not shown: the dial, and each timer with its Stop.
                    // The minutes: the usual lengths, on one row where they fit, else two, between one less and one more
                    Row {
                        id: minutesRow
                        visible: timerPage.idle
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: Style.stepItem
                        AppAction {
                            anchors.verticalCenter: parent.verticalCenter
                            flat: true
                            width: height; height: Style.space(32)
                            enabled: page.presetMinutes > 1
                            accessibleName: Words.tr("One minute less")
                            onClicked: page.presetMinutes = Math.max(1, page.presetMinutes - 1)
                            Icon { anchors.centerIn: parent; name: "minus"; size: Style.iconSmall; color: parent.ink }
                        }
                        Grid {
                            id: presets
                            anchors.verticalCenter: parent.verticalCenter
                            columns: timerControls.width >= Style.space(380) ? 7 : 4
                            spacing: Style.stepTight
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
                                delegate: AppAction {
                                    id: preset
                                    required property var modelData
                                    flat: true
                                    enabled: timerPage.idle
                                    selected: page.presetMinutes === modelData.m && timerPage.idle
                                    height: Style.space(32)
                                    width: presetWords.implicitWidth + Style.stepItem * 2
                                    accessibleName: Words.n(modelData.m, "{n} minute", "{n} minutes")
                                    Accessible.checkable: true
                                    Accessible.checked: selected
                                    onClicked: page.presetMinutes = modelData.m
                                    Label {
                                        id: presetWords
                                        anchors.centerIn: parent
                                        text: preset.modelData.t   // words: a length, as the dial's figures
                                        font.family: Style.monoFamily
                                        font.pixelSize: Style.body
                                        font.weight: preset.selected ? Font.DemiBold : Font.Normal
                                        color: preset.selected ? Theme.accentText : Theme.foreground
                                        dim: preset.selected || preset.hovered ? 1 : Style.textDim
                                    }
                                }
                            }
                        }
                        AppAction {
                            anchors.verticalCenter: parent.verticalCenter
                            flat: true
                            width: height; height: Style.space(32)
                            enabled: page.presetMinutes < 720
                            accessibleName: Words.tr("One minute more")
                            onClicked: page.presetMinutes = Math.min(720, page.presetMinutes + 1)
                            Icon { anchors.centerIn: parent; name: "plus"; size: Style.iconSmall; color: parent.ink }
                        }
                    }

                    // What it is for, if you like, and Start
                    Row {
                        id: labelRow
                        visible: timerPage.idle
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: Style.stepItem
                        TypeBox {
                            id: lblInput
                            width: Math.min(Style.space(360), timerControls.width) - startButton.width - labelRow.spacing
                            enabled: timerPage.idle && page.mode === "timer"
                            hint: Words.tr("Label (optional)")
                            text: page.timerLabel
                            onEdited: page.timerLabel = text
                            onAccepted: if (timerPage.idle) page.store.startTimer(page.presetMinutes * 60, page.timerLabel)
                        }
                        AppAction {
                            id: startButton
                            primary: true
                            enabled: !page.store.busy
                            height: Sizes.buttonHeight
                            width: startWords.implicitWidth + Style.stepBlock * 2
                            accessibleName: startWords.text
                            onClicked: page.store.startTimer(page.presetMinutes * 60, page.timerLabel)
                            Label {
                                id: startWords
                                anchors.centerIn: parent
                                text: Words.tr("Start {n} min", { n: page.presetMinutes })
                                font.features: { "tnum": 1 }
                                color: parent.ink
                                font.weight: parent.labelWeight
                            }
                        }
                    }

                    // Every running timer, the soonest first, each with its own Stop (takumi timer stop <id>).
                    Column {
                        id: running
                        visible: !timerPage.idle
                        width: parent.width
                        spacing: Style.stepTight
                        Repeater {
                            // Sorted out again each second: a timer keeps its row, or a press on its Stop would be lost
                            model: ScriptModel { values: page.runningTimers; objectProp: "id" }
                            delegate: Item {
                                id: timerRow
                                required property var modelData
                                readonly property int remaining: Math.max(0, modelData.at - page.store.nowSec)
                                width: parent.width
                                height: Sizes.buttonHeight
                                Label {
                                    anchors { left: parent.left; right: timerStop.left; rightMargin: Style.stepGroup; verticalCenter: parent.verticalCenter }
                                    text: (timerRow.modelData.text || Words.tr("Timer")) + " · " + Words.tr("{time} left", { time: page.formatDurSec(timerRow.remaining) })
                                    font.features: { "tnum": 1 }
                                }
                                AppAction {
                                    id: timerStop
                                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                    enabled: !page.store.busy
                                    height: Sizes.buttonHeight
                                    width: stopWords.implicitWidth + Style.stepRegionWide * 2
                                    accessibleName: Words.tr("Stop {name}", { name: timerRow.modelData.text || Words.tr("Timer") })
                                    onClicked: page.store.stopTimer(timerRow.modelData.id)
                                    Label { id: stopWords; anchors.centerIn: parent; text: Words.tr("Stop"); color: parent.ink }
                                }
                            }
                        }
                    }
                }
            }
        }

        // ============================================================
        // MODE 3: STOPWATCH (Space starts and pauses, L laps, R resets)
        // ============================================================
        Stage {
            id: stopwatchStage
            visible: page.mode === "stopwatch"
            anchors.fill: parent
            Grid {
                id: stopwatchPage
                anchors.horizontalCenter: parent.horizontalCenter
                // What is under the dial when they stand one above the other
                readonly property real under: Sizes.buttonHeight + Style.stepRegion + (laps.visible ? laps.height + Style.stepRegion : 0)
                readonly property bool side: page.besideDial(stopwatchStage, under)
                columns: side ? 2 : 1
                rowSpacing: Style.stepRegion
                columnSpacing: Style.stepRegionWide
                horizontalItemAlignment: Grid.AlignHCenter
                verticalItemAlignment: Grid.AlignVCenter

                Dial {
                    id: stopwatchDial
                    implicitWidth: page.dialIn(stopwatchStage, stopwatchPage.side, stopwatchPage.under)
                    implicitHeight: implicitWidth
                    active: page.swRunning
                    progress: (page.swElapsedMs % 60000) / 60000.0
                    readout: page.formatSwMs(page.swElapsedMs)
                    subtext: page.swRunning ? Words.tr("L for lap") : (page.swElapsedMs > 0 ? Words.tr("Paused · R to reset") : Words.tr("Space to start"))
                }

                Column {
                    id: stopwatchControls
                    width: stopwatchPage.side ? Math.min(Style.space(320), stopwatchStage.width - stopwatchDial.width - stopwatchPage.columnSpacing)
                                              : Math.min(stopwatchStage.width, Sizes.columnMax)
                    spacing: Style.stepRegion

                    Row {
                        id: stopwatchActions
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: Style.stepGroup
                        readonly property int room: Math.max(0, parent.width - 2 * spacing)
                        readonly property int secondaryWidth: Math.min(Style.space(88), Math.floor(room / 3))
                        readonly property int primaryWidth: Math.min(Style.space(128), room - 2 * secondaryWidth)

                        AppAction {
                            height: Sizes.buttonHeight; width: stopwatchActions.primaryWidth
                            primary: !page.swRunning
                            accessibleName: swStartLabel.text
                            onClicked: page.toggleStopwatch()
                            Label {
                                id: swStartLabel
                                anchors.centerIn: parent
                                text: page.swRunning ? Words.tr("Pause") : (page.swElapsedMs > 0 ? Words.tr("Resume") : Words.tr("Start"))
                                color: parent.ink
                                font.weight: parent.labelWeight
                            }
                        }
                        AppAction {
                            height: Sizes.buttonHeight; width: stopwatchActions.secondaryWidth
                            enabled: page.swRunning
                            accessibleName: swLapLabel.text
                            onClicked: page.lapStopwatch()
                            Label { id: swLapLabel; anchors.centerIn: parent; text: Words.tr("Lap"); color: parent.ink }
                        }
                        AppAction {
                            height: Sizes.buttonHeight; width: stopwatchActions.secondaryWidth
                            flat: true
                            enabled: page.swElapsedMs > 0 && !page.swRunning
                            accessibleName: swResetLabel.text
                            onClicked: page.resetStopwatch()
                            Label { id: swResetLabel; anchors.centerIn: parent; text: Words.tr("Reset"); color: parent.ink }
                        }
                    }

                    ListView {
                        id: laps
                        Fades { view: laps }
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
                                color: Theme.tint(Style.lineHair)
                            }
                            Label {
                                anchors.left: parent.left
                                anchors.verticalCenter: parent.verticalCenter
                                text: Words.tr("Lap {n}", { n: modelData.num })
                                dim: Style.textDim
                                font.family: Style.monoFamily
                                font.pixelSize: Style.micro
                                font.weight: Font.Normal
                            }
                            Label {
                                anchors.centerIn: parent
                                text: "+" + page.formatSwMs(modelData.splitMs)
                                dim: Style.textDim
                                font.family: Style.monoFamily
                                font.pixelSize: Style.body
                                font.weight: Font.Normal
                            }
                            Label {
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                text: page.formatSwMs(modelData.totalMs)
                                font.family: Style.monoFamily
                                font.pixelSize: Style.body
                                font.weight: Font.Normal
                            }
                        }
                    }
                }
            }
        }
    }

    // What just happened, on every page: a timer started, a city added. A failure says why in red and stays until
    // it is dismissed; a city removed offers Undo while the line shows (ClockModel.flash).
    Rectangle {
        id: notice
        visible: page.store.noticeText !== ""
        readonly property int pad: Style.stepBlock
        readonly property int buttons: (undoNotice.visible ? undoNotice.width + Style.stepItem : 0)
                                     + (dismissNotice.visible ? dismissNotice.width + Style.stepItem : 0)
        readonly property int most: page.width - Style.stepRegion * 2
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: Style.stepRegion }
        width: Math.min(most, Math.ceil(noticeWords.implicitWidth) + buttons + pad * 2)
        height: Math.max(Sizes.buttonHeight, noticeWords.height + Style.stepItem * 2)
        radius: Style.fieldRadius
        color: Theme.surface
        border.width: Style.hairline
        border.color: page.store.noticeFailed ? Theme.withAlpha(Theme.danger, 0.55) : Theme.tint(Style.lineHair)
        z: 10
        Accessible.role: Accessible.AlertMessage
        Accessible.name: noticeWords.text
        Label {
            id: noticeWords
            x: notice.pad
            anchors.verticalCenter: parent.verticalCenter
            width: notice.width - notice.pad * 2 - notice.buttons
            text: page.store.noticeText
            color: page.store.noticeFailed ? Theme.dangerText : Theme.foreground
            wrapMode: Text.Wrap
            elide: Text.ElideNone
            font.weight: Font.Normal
        }
        AppAction {
            id: undoNotice
            anchors { right: dismissNotice.visible ? dismissNotice.left : parent.right; rightMargin: Style.stepItem; verticalCenter: parent.verticalCenter }
            visible: page.store.noticeUndo !== null
            flat: true
            height: Style.space(30)
            width: undoWords.implicitWidth + Style.stepGroup * 2
            accessibleName: undoWords.text
            onClicked: page.store.undoRemove()
            Label { id: undoWords; anchors.centerIn: parent; text: Words.tr("Undo"); color: Theme.accentText; font.pixelSize: Style.caption }
        }
        AppAction {
            id: dismissNotice
            anchors { right: parent.right; rightMargin: Style.stepItem; verticalCenter: parent.verticalCenter }
            visible: page.store.noticeFailed
            flat: true
            width: Style.space(30); height: width
            accessibleName: Words.tr("Dismiss")
            onClicked: page.store.dismissNotice()
            Icon {
                anchors.centerIn: parent
                name: "cross"; size: Style.iconSmall
                color: Theme.withAlpha(Theme.foreground, Style.textDim)
            }
        }
    }
}
