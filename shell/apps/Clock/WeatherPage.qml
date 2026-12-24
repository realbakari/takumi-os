// Clock's Weather page. What it is for: knowing what the sky will do, and when. So it opens on one sentence
// saying what changes next, then the next 24 hours as one drawing (the temperature as a line, the chance of rain
// under it, night and day behind it), ten days with each day's range set against the whole stretch, and the
// measures a person plans by, each with a small drawing where a drawing says more than a number: the wind on a
// compass, the sun on its arc, the moon as it is lit.
// Everything on it is one answer from `takumi weather days --json` (lib/weather.sh), kept half an hour a place;
// every sentence comes from there too. Opening the page asks Open-Meteo nothing unless Today already shows the
// weather: until then it says what would be sent, and asks only when you press.
import QtQuick
import Quickshell.Io
import "../Look"
import "../Parts"

Item {
    id: weather
    required property var store          // ClockModel: its cities are the places offered
    property bool active: false
    property var got: null               // the answer on screen, or { shown: false, place } while the weather is off
    property string place: ""            // "" is Today's place; otherwise one of the clock's cities
    property string problem: ""
    readonly property bool busy: ask.running || turnOn.running
    property string requestedPlace: ""
    readonly property bool has: got !== null && got.now !== undefined
    readonly property bool off: got !== null && got.shown === false && !has
    readonly property bool twelve: got !== null && got.format === "12h"
    // The small forecast labels are information, including on pale backgrounds.
    readonly property color detailInk: Theme.tint(0.86)
    readonly property bool wide: width >= Style.space(760)
    readonly property real leftWidth: wide ? Math.round((width - Style.stepRegionWide) * 0.52) : width
    readonly property real rightWidth: wide ? width - leftWidth - Style.stepRegionWide : width
    property real offset: 0              // how far the page is scrolled
    property int foot: Style.stepRegion  // the room left under its last line
    readonly property real room: Math.max(0, sheet.height - height)
    onRoomChanged: offset = Math.min(offset, room)
    clip: true

    function look(where, pressed) {
        if (place !== where || off) {
            got = null;
            offset = 0;
        }
        place = where;
        problem = "";
        if (ask.running) return; // finishLook will request the latest choice.
        requestedPlace = where;
        ask.command = ["takumi", "weather", "days", "--json"].concat(pressed ? [] : ["--if-on"]).concat(where !== "" ? [where] : []);
        ask.running = true;
    }
    function finishLook(code, out, err) {
        if (requestedPlace !== place) { look(place, true); return; }
        if (code === 0) {
            let j = null;
            try { j = JSON.parse(out); } catch (e) {}
            const forecast = j && j.now && j.unit && j.sun && j.moon && j.wind && j.rain && j.air && j.far && j.pressure
                && j.uv && Array.isArray(j.days) && j.days.length > 0 && Array.isArray(j.hours) && j.hours.length > 0;
            if (forecast || (j && j.now === undefined && j.shown === false)) {
                got = j;
                offset = 0;
                return;
            }
        }
        problem = err.trim().split("\n").pop() || Words.tr("Open-Meteo did not answer: no weather for now");
    }
    function hourWord(h) { return twelve ? ((h % 12) || 12) + (h < 12 ? "\u00a0AM" : "\u00a0PM") : (h < 10 ? "0" : "") + h; }
    function clockWord(hm) {   // "17:14" as the clock is set
        if (!twelve || !hm) return hm || "";
        const h = Number(hm.slice(0, 2));
        return ((h % 12) || 12) + hm.slice(2) + (h < 12 ? "\u00a0AM" : "\u00a0PM");
    }
    function dayWord(d, i) { return i === 0 ? Words.tr("Today") : Words.locale.standaloneDayName(d.weekday, Locale.LongFormat); }
    function cap(s) { return s ? s.charAt(0).toUpperCase() + s.slice(1) : ""; }
    function amount(n, unit) { return Words.figure(n) + "\u00a0" + unit; }     // "1,5 mm", on one line
    function degrees(n) { return String(n).replace("-", "−"); }     // below zero, a real minus, as wide as the figures
    // The widest of the ten days' words and figures, to say whether a day's row has them on one line
    FontMetrics { id: captionMetrics; font.family: Style.uiFamily; font.pixelSize: Style.caption }
    readonly property real daysWords: !has ? 0 : Math.max.apply(null, got.days.map(d => captionMetrics.advanceWidth(d.words
        + (d.rain >= 20 ? " · " + Words.percent(d.rain) : "") + (d.wet >= 1 ? " · " + amount(d.wet, got.unit.rain) : ""))))
    readonly property int spanLow: has ? Math.min.apply(null, got.days.map(d => d.low)) : 0
    readonly property int spanHigh: has ? Math.max.apply(null, got.days.map(d => d.high)) : 1

    onActiveChanged: if (active && got === null) look("", false)

    Process {
        id: ask
        stdout: StdioCollector { id: forecastOut }
        stderr: StdioCollector { id: forecastErr }
        onExited: code => weather.finishLook(code, forecastOut.text, forecastErr.text)
    }
    Process {
        id: turnOn
        command: ["takumi", "weather", "on"]
        stderr: StdioCollector { id: turnErr }
        onExited: code => {
            if (code === 0) weather.look("", true);
            else weather.problem = turnErr.text.trim().split("\n").pop() || Words.tr("That did not work");
        }
    }

    Travel { at: weather.offset; room: weather.room; onMoved: to => weather.offset = to }
    Follow { inside: sheet; at: weather.offset; room: weather.room; onMoved: to => weather.offset = to }
    Fades { view: weather; above: weather.offset; below: weather.room - weather.offset }

    // A Canvas retains pixels until painted again. Use the finished palette, including
    // phase and preview changes, even when this forecast stays cached for half an hour.
    component ForecastDrawing: Canvas {
        readonly property int paletteRevision: Theme.revision
        onPaletteRevisionChanged: requestPaint()
        onVisibleChanged: if (visible) requestPaint()
    }

    // A word you press: a place, or one of the two things the off page offers.
    component Word: Pressable {
        id: word
        keyboard: true
        property string text: ""
        property bool chosen: false
        implicitWidth: wordText.implicitWidth + Style.stepGroup * 2
        implicitHeight: Sizes.chipHeight
        accessibleName: text
        color: pressed ? Theme.tint(Style.fillPressed) : hovered ? Theme.tint(Style.fillHover) : (chosen ? Theme.accentTint(Style.fillSelected) : "transparent")
        Text {
            id: wordText
            anchors.centerIn: parent
            text: word.text
            color: word.chosen ? Theme.accent : Theme.foreground
            font.family: Style.uiFamily
            font.pixelSize: Style.body
        }
    }

    // A section's name, small, over a hairline.
    component Part: Item {
        property string text: ""
        implicitHeight: partText.implicitHeight + Style.stepItem
        height: implicitHeight
        Text {
            id: partText
            width: parent.width
            wrapMode: Text.WordWrap
            text: parent.text
            color: weather.detailInk
            font.family: Style.uiFamily
            font.pixelSize: Style.caption
        }
        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: Style.hairline; color: Theme.tint(0.08) }
    }

    // One measure: what it is, its number, a line that says what the number means, and room for a drawing.
    component Measure: Item {
        id: measure
        property string label: ""
        property string value: ""
        property string note: ""
        default property alias drawing: slot.data
        height: Style.space(84)
        Column {
            anchors.left: parent.left
            anchors.right: slot.left; anchors.rightMargin: Style.stepItem
            anchors.verticalCenter: parent.verticalCenter
            spacing: Style.stepHair
            Text { text: measure.label; color: weather.detailInk; font.family: Style.uiFamily; font.pixelSize: Style.micro }
            Text {
                width: parent.width
                text: measure.value
                fontSizeMode: Text.HorizontalFit
                minimumPixelSize: Style.body
                color: Theme.foreground
                elide: Text.ElideRight
                font.family: Style.uiFamily
                font.pixelSize: Style.heading
            }
            Text {
                width: parent.width
                text: measure.note
                color: weather.detailInk
                elide: Text.ElideRight
                font.family: Style.uiFamily
                font.pixelSize: Style.caption
            }
        }
        Item {
            id: slot
            anchors.right: parent.right; anchors.rightMargin: Style.stepItem
            anchors.verticalCenter: parent.verticalCenter
            width: children.length > 0 ? Style.space(52) : 0
            height: Style.space(52)
        }
    }

    Column {
        id: sheet
        width: parent.width
        y: -weather.offset
        spacing: Style.stepBlock
        bottomPadding: weather.foot

        // The places: Today's, then your other cities. Pressing one asks about it.
        Flow {
            width: parent.width
            spacing: Style.stepTight
            visible: (weather.store.cities || []).length > 0 && !weather.off
            Word { text: weather.place === "" && weather.has ? weather.got.place : Words.tr("Here"); chosen: weather.place === ""; onClicked: weather.look("", true) }
            Repeater {
                model: weather.store.cities || []
                delegate: Word {
                    required property var modelData
                    text: modelData.city
                    chosen: weather.place === modelData.city
                    onClicked: weather.look(modelData.city, true)
                }
            }
        }

        // Off: say what asking sends, and wait to be asked
        Column {
            visible: weather.off && !weather.busy
            width: Math.min(parent.width, Sizes.columnMax)
            spacing: Style.stepGroup
            Text { text: Words.tr("The weather is off"); color: Theme.foreground; font.family: Style.uiFamily; font.pixelSize: Style.heading }
            Text {
                width: parent.width
                wrapMode: Text.Wrap
                lineHeight: 1.25
                // Never "your city, , and": with no place read yet, the sentence leaves the name out.
                text: weather.got && weather.got.place
                    ? Words.tr("It comes from Open-Meteo. Asking sends the name of your city, {place}, and where on the map that is; nothing else, and no account.", { place: weather.got.place })
                    : Words.tr("It comes from Open-Meteo. Asking sends the name of your city and where on the map that is; nothing else, and no account.")
                color: weather.detailInk
                font.family: Style.uiFamily
                font.pixelSize: Style.body
            }
            Flow {
                width: parent.width
                spacing: Style.stepTight
                Word { text: Words.tr("Ask once"); chosen: true; onClicked: weather.look("", true) }
                Word { text: Words.tr("Show it in Today too"); onClicked: turnOn.running = true }
            }
        }

        // Asking, with nothing on screen yet: say so, rather than a blank page.
        Label {
            visible: weather.busy && !weather.has
            width: parent.width
            text: Words.tr("Asking Open-Meteo about {place}…", { place: weather.place || Words.tr("your city") })
            dim: Style.textDim
        }
        // It did not answer: what went wrong, and a way on. A forecast already on screen stays under it, and the
        // line says it is the last one and when it was asked, rather than that there is no weather.
        Row {
            visible: weather.problem !== "" && !weather.busy
            width: parent.width
            spacing: Style.stepGroup
            Label {
                width: Math.min(implicitWidth, parent.width - again.width - parent.spacing)
                anchors.verticalCenter: parent.verticalCenter
                text: weather.has && weather.got.fetched
                    ? Words.tr("Couldn’t reach Open-Meteo · showing the forecast from {time}", { time: weather.clockWord(Qt.formatTime(new Date(weather.got.fetched * 1000), "HH:mm")) })
                    : weather.problem
                dim: weather.has ? Style.textDim : 1
                wrapMode: Text.Wrap; elide: Text.ElideNone
            }
            AppAction {
                id: again
                visible: !weather.off
                anchors.verticalCenter: parent.verticalCenter
                height: Sizes.chipHeight
                width: againWords.implicitWidth + Style.stepBlock * 2
                accessibleName: againWords.text
                onClicked: weather.look(weather.place, true)
                Label { id: againWords; anchors.centerIn: parent; text: Words.tr("Ask again"); color: again.ink }
            }
        }

        // ---- Now: the number, the sky, and the sentence that says what changes
        Item {
            visible: weather.has
            width: parent.width
            readonly property bool stacked: width - degrees.implicitWidth < Style.space(200)
            height: stacked ? degrees.implicitHeight + Style.stepItem + said.height : Math.max(degrees.implicitHeight, said.height)
            Text {
                id: degrees
                y: parent.stacked ? 0 : Math.round((parent.height - height) / 2)
                text: weather.has ? weather.degrees(weather.got.now.temp) + "°" : ""
                color: Theme.foreground
                font.family: Style.uiFamily
                font.pixelSize: weather.wide ? Sizes.heroClockWide : Sizes.heroClock
                font.weight: 300
            }
            Column {
                id: said
                x: parent.stacked ? 0 : degrees.width + Style.stepRegion
                y: parent.stacked ? degrees.height + Style.stepItem : Math.round((parent.height - height) / 2)
                width: Math.max(0, parent.width - x)
                spacing: Style.stepSnug
                Row {
                    width: parent.width
                    spacing: Style.stepItem
                    Icon { id: currentSky; anchors.verticalCenter: parent.verticalCenter; name: weather.has ? weather.got.now.glyph : "sun"; size: Style.space(22); color: weather.detailInk }
                    Text {
                        width: Math.max(0, parent.width - currentSky.width - parent.spacing)
                        wrapMode: Text.Wrap
                        text: weather.has ? Words.tr("{sky} in {place}", { sky: weather.cap(weather.got.now.words), place: weather.got.place }) : ""
                        color: Theme.foreground
                        font.family: Style.uiFamily
                        font.pixelSize: Style.heading
                    }
                }
                Text {
                    width: parent.width
                    wrapMode: Text.Wrap
                    text: weather.has ? weather.got.summary : ""
                    color: Theme.foreground
                    font.family: Style.uiFamily
                    font.pixelSize: Style.subtitle
                }
                Text {
                    width: parent.width
                    wrapMode: Text.Wrap
                    // What it feels like is said only where it differs, with why
                    readonly property bool differs: weather.has && Math.abs(weather.got.now.temp - weather.got.now.feels) >= 2
                    text: !weather.has ? "" : !differs ? Words.tr("High {high}° · low {low}°", { high: weather.degrees(weather.got.now.high), low: weather.degrees(weather.got.now.low) })
                        : Words.tr("{name}: {why}", {
                            name: Words.tr("High {high}° · low {low}° · feels like {feels}°", { high: weather.degrees(weather.got.now.high), low: weather.degrees(weather.got.now.low), feels: weather.degrees(weather.got.now.feels) }),
                            why: weather.got.now.feels_why.charAt(0).toLowerCase() + weather.got.now.feels_why.slice(1) })
                    color: weather.detailInk
                    font.family: Style.uiFamily
                    font.pixelSize: Style.caption
                }
            }
        }

        // ---- The next 24 hours, as one drawing
        Column {
            visible: weather.has
            width: parent.width
            spacing: Style.stepItem
            Part { width: parent.width; text: Words.tr("The next 24 hours · the line is the temperature, the bars the chance of rain, the shade the night") }
            Item {
                id: day
                width: parent.width
                height: Style.space(188)
                readonly property var hours: weather.has ? weather.got.hours : []
                readonly property real edge: Style.space(weather.twelve ? 22 : 18)
                readonly property real step: hours.length > 1 ? (width - edge * 2) / (hours.length - 1) : 0
                readonly property real ceiling: Style.space(50)         // room for a glyph and a number over the line
                readonly property real floor: height - Style.space(44)   // rain and hours each have a line below the plot
                readonly property int coolest: hours.length ? Math.min.apply(null, hours.map(h => h.temp)) : 0
                readonly property int warmest: hours.length ? Math.max.apply(null, hours.map(h => h.temp)) : 1
                function across(i) { return edge + i * step; }
                function up(t) { return floor - Style.space(26) - (warmest === coolest ? 0.5 : (t - coolest) / (warmest - coolest)) * (floor - Style.space(26) - ceiling); }

                ForecastDrawing {
                    id: drawn
                    anchors.fill: parent
                    antialiasing: true
                    property var of: day.hours
                    onOfChanged: requestPaint()
                    onWidthChanged: requestPaint()
                    onPaint: {
                        const ctx = getContext("2d"), h = day.hours;
                        ctx.reset();
                        if (h.length < 2) return;
                        // Night, behind everything
                        ctx.fillStyle = Theme.tint(0.04);
                        for (let i = 0; i < h.length; i++) {
                            if (h[i].day) continue;
                            const x0 = i === 0 ? 0 : day.across(i) - day.step / 2, x1 = i === h.length - 1 ? width : day.across(i) + day.step / 2;
                            ctx.fillRect(x0, 0, x1 - x0, day.floor);
                        }
                        // The chance of rain, standing on the floor
                        ctx.fillStyle = Theme.tint(0.24);
                        const tall = Style.space(22), wide = Math.max(2, day.step * 0.5);
                        for (let i = 0; i < h.length; i++) {
                            if (h[i].rain < 5) continue;
                            const bar = Math.max(1, tall * h[i].rain / 100);
                            ctx.fillRect(day.across(i) - wide / 2, day.floor - bar, wide, bar);
                        }
                        // The temperature: one curve through every hour, leaning on the hours either side of each
                        // and never bulging past the two it joins
                        const ys = h.map(o => day.up(o.temp)), last = h.length - 1;
                        const held = (v, a, b) => Math.max(Math.min(a, b), Math.min(Math.max(a, b), v));
                        ctx.beginPath();
                        ctx.moveTo(day.across(0), ys[0]);
                        for (let i = 0; i < last; i++) {
                            const before = ys[Math.max(0, i - 1)], after = ys[Math.min(last, i + 2)];
                            ctx.bezierCurveTo(day.across(i) + day.step / 3, held(ys[i] + (ys[i + 1] - before) / 6, ys[i], ys[i + 1]),
                                              day.across(i + 1) - day.step / 3, held(ys[i + 1] - (after - ys[i]) / 6, ys[i], ys[i + 1]),
                                              day.across(i + 1), ys[i + 1]);
                        }
                        ctx.lineWidth = Math.max(1.5, Style.hairline * 2);
                        ctx.strokeStyle = Theme.tint(Style.textDim);
                        ctx.stroke();
                        ctx.lineTo(day.across(h.length - 1), day.floor);
                        ctx.lineTo(day.across(0), day.floor);
                        ctx.closePath();
                        ctx.fillStyle = Theme.tint(0.04);
                        ctx.fill();
                        // The floor
                        ctx.fillStyle = Theme.tint(0.10);
                        ctx.fillRect(0, day.floor, width, Style.hairline);
                    }
                }
                // Every third hour: the sky, the number on the line, and the hour under the floor
                Repeater {
                    model: day.hours
                    delegate: Item {
                        id: mark
                        required property var modelData
                        required property int index
                        visible: index % (day.step * 3 < width ? 6 : 3) === 0
                        x: day.across(index) - width / 2
                        width: Style.space(48)
                        height: day.height
                        Icon { anchors.horizontalCenter: parent.horizontalCenter; y: 0; name: mark.modelData.glyph; size: Style.iconSmall; color: weather.detailInk }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: day.up(mark.modelData.temp) - implicitHeight - Style.stepSnug
                            text: weather.degrees(mark.modelData.temp) + "°"
                            color: Theme.foreground
                            font.family: Style.uiFamily
                            font.pixelSize: Style.body
                        }
                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: day.up(mark.modelData.temp) - height / 2
                            width: Style.space(6); height: width; radius: width / 2
                            color: Theme.background
                            border.width: Math.max(1.5, Style.hairline * 2); border.color: mark.index === 0 ? Theme.accent : Theme.withAlpha(Theme.foreground, Style.textDim)   // the accent is now
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: day.floor + Style.stepHair
                            visible: mark.modelData.rain >= 20
                            text: Words.percent(mark.modelData.rain)
                            color: Theme.foreground
                            font.family: Style.uiFamily
                            font.pixelSize: Style.micro
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: day.floor + Style.space(20)
                            text: mark.index === 0 ? Words.tr("Now") : weather.hourWord(mark.modelData.hour)
                            color: mark.index === 0 ? Theme.foreground : weather.detailInk
                            font.family: Style.uiFamily
                            font.pixelSize: Style.micro
                        }
                    }
                }
            }
        }

        // ---- Ten days beside the measures (under them when the window is narrow)
        Item {
            visible: weather.has
            width: parent.width
            height: weather.wide ? Math.max(days.height, measures.height) : days.height + Style.stepBlock + measures.height

            Column {
                id: days
                width: weather.leftWidth
                // Two headings side by side stand on one line, whichever of them wraps.
                Part { id: daysHead; width: parent.width; height: weather.wide ? Math.max(implicitHeight, nowHead.implicitHeight) : implicitHeight
                       text: Words.tr("Ten days · each day’s low and high, set against the whole stretch") }
                Repeater {
                    model: weather.has ? weather.got.days : []
                    delegate: Item {
                        id: row
                        required property var modelData
                        required property int index
                        readonly property real span: Math.max(1, weather.spanHigh - weather.spanLow)
                        width: days.width
                        // The day's figures (its chance of rain, how much) are never cut: its words give way first. A row
                        // too narrow for the words and the figures on one line, beside the range, puts them under the day's name.
                        readonly property string figures: (modelData.rain >= 20 ? Words.percent(modelData.rain) : "")
                            + (modelData.rain >= 20 && modelData.wet >= 1 ? " · " : "")
                            + (modelData.wet >= 1 ? weather.amount(modelData.wet, weather.got.unit.rain) : "")
                        readonly property real beside: width - Math.min(Style.space(98), Math.floor(width * 0.25)) - sky.width - Style.stepItem * 4
                            - low.width - track.width - high.width
                        readonly property bool compact: width < Style.space(360) || beside < weather.daysWords
                        height: Style.space(compact ? 58 : 40)
                        Rectangle { visible: row.index > 0; width: parent.width; height: Style.hairline; color: Theme.tint(0.06) }
                        Text {
                            id: name
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.verticalCenterOffset: row.compact ? -Style.stepItem : 0
                            width: row.compact ? Math.max(0, low.x - sky.width - Style.stepGroup) : Math.min(Style.space(98), Math.floor(parent.width * 0.25))
                            text: weather.dayWord(row.modelData, row.index)
                            color: Theme.foreground
                            elide: Text.ElideRight
                            font.family: Style.uiFamily
                            font.pixelSize: Style.body
                            font.weight: row.index === 0 ? 600 : 400
                        }
                        Icon { id: sky; anchors.left: name.right; anchors.verticalCenter: name.verticalCenter; name: row.modelData.glyph; size: Style.iconSmall; color: row.modelData.rain >= 50 ? Theme.accent : weather.detailInk }
                        Item {
                            id: dayLine
                            anchors.left: row.compact ? parent.left : sky.right
                            anchors.leftMargin: row.compact ? 0 : Style.stepItem
                            anchors.right: low.left; anchors.rightMargin: Style.stepItem
                            y: row.compact ? name.y + name.height : Math.round((parent.height - height) / 2)
                            height: skyWords.implicitHeight
                            Text {
                                id: skyWords
                                width: Math.min(implicitWidth, Math.max(0, dayLine.width - skyFigures.width))
                                text: row.modelData.words + (row.figures !== "" ? " · " : "")
                                color: weather.detailInk
                                elide: Text.ElideRight
                                font.family: Style.uiFamily
                                font.pixelSize: Style.caption
                            }
                            Text {
                                id: skyFigures
                                anchors.left: skyWords.right
                                width: Math.min(implicitWidth, dayLine.width)
                                text: row.figures
                                color: weather.detailInk
                                elide: Text.ElideRight
                                font.family: Style.uiFamily
                                font.pixelSize: Style.caption
                                font.features: { "tnum": 1 }
                            }
                        }
                        Text {
                            id: low
                            anchors.right: track.left; anchors.rightMargin: Style.stepItem
                            anchors.verticalCenter: parent.verticalCenter
                            width: Style.space(30)
                            horizontalAlignment: Text.AlignRight
                            text: weather.degrees(row.modelData.low) + "°"
                            color: weather.detailInk
                            font.family: Style.uiFamily
                            font.pixelSize: Style.body
                        }
                        Rectangle {
                            id: track
                            anchors.right: high.left; anchors.rightMargin: Style.stepItem
                            anchors.verticalCenter: parent.verticalCenter
                            width: Math.min(Style.space(120), Math.floor(parent.width * 0.21)); height: Sizes.miniBarHeight; radius: height / 2
                            color: Theme.tint(0.08)
                            Rectangle {
                                x: Math.round(parent.width * (row.modelData.low - weather.spanLow) / row.span)
                                width: Math.max(parent.height, Math.round(parent.width * (row.modelData.high - row.modelData.low) / row.span))
                                height: parent.height; radius: height / 2
                                color: row.index === 0 ? Theme.accent : Theme.tint(Style.textDim)   // the accent is today
                            }
                        }
                        Text {
                            id: high
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            width: Style.space(30)
                            horizontalAlignment: Text.AlignRight
                            text: weather.degrees(row.modelData.high) + "°"
                            color: Theme.foreground
                            font.family: Style.uiFamily
                            font.pixelSize: Style.body
                        }
                    }
                }
            }

            Column {
                id: measures
                x: weather.wide ? weather.leftWidth + Style.stepRegionWide : 0
                y: weather.wide ? 0 : days.height + Style.stepBlock
                width: weather.rightWidth
                Part { id: nowHead; width: parent.width; height: weather.wide ? Math.max(implicitHeight, daysHead.implicitHeight) : implicitHeight
                       text: Words.tr("Now, measured") }
                Grid {
                    id: grid
                    width: parent.width
                    columns: width >= Style.space(440) ? 2 : 1
                    readonly property real cell: Math.floor(width / columns)

                    Measure {
                        width: grid.cell
                        label: Words.tr("Wind")
                        value: weather.has ? weather.amount(weather.got.wind.speed, weather.got.unit.wind) + " " + weather.got.wind.compass : ""
                        note: weather.has ? weather.cap(weather.got.wind.words) + " · " + Words.tr("gusts {speed}", { speed: weather.got.wind.gusts }) : ""
                        // A compass: north is up, and the arrow flies the way the wind blows
                        ForecastDrawing {
                            anchors.fill: parent
                            antialiasing: true
                            property real from: weather.has ? weather.got.wind.from : 0
                            onFromChanged: requestPaint()
                            onPaint: {
                                const ctx = getContext("2d"), c = width / 2, r = width / 2 - 2;
                                ctx.reset();
                                ctx.lineWidth = Math.max(1, Style.hairline);
                                ctx.strokeStyle = Theme.tint(0.22);
                                ctx.beginPath(); ctx.arc(c, c, r, 0, Math.PI * 2); ctx.stroke();
                                for (let k = 0; k < 4; k++) {
                                    const a = k * Math.PI / 2;
                                    ctx.beginPath(); ctx.moveTo(c + Math.sin(a) * r, c - Math.cos(a) * r); ctx.lineTo(c + Math.sin(a) * (r - (k === 0 ? 7 : 4)), c - Math.cos(a) * (r - (k === 0 ? 7 : 4))); ctx.stroke();
                                }
                                const a = from * Math.PI / 180, sx = Math.sin(a), sy = -Math.cos(a), len = r - 9;
                                ctx.strokeStyle = Theme.foreground; ctx.fillStyle = Theme.foreground;
                                ctx.lineWidth = Math.max(1.5, Style.hairline * 2);
                                ctx.beginPath(); ctx.moveTo(c + sx * len, c + sy * len); ctx.lineTo(c - sx * (len - 5), c - sy * (len - 5)); ctx.stroke();
                                const tx = c - sx * len, ty = c - sy * len, px = -sy, py = sx;
                                ctx.beginPath(); ctx.moveTo(tx, ty); ctx.lineTo(tx + sx * 8 + px * 4, ty + sy * 8 + py * 4); ctx.lineTo(tx + sx * 8 - px * 4, ty + sy * 8 - py * 4); ctx.closePath(); ctx.fill();
                            }
                        }
                    }
                    Measure {
                        width: grid.cell
                        label: Words.tr("Sun")
                        value: weather.has ? Words.tr("{rise} to {set}", { rise: weather.clockWord(weather.got.sun.rise), set: weather.clockWord(weather.got.sun.set) }) : ""
                        note: weather.has ? Words.tr("{span} of daylight", { span: weather.got.sun.light }) : ""
                        // The day's arc over the horizon, and the sun where it is on it
                        ForecastDrawing {
                            anchors.fill: parent
                            antialiasing: true
                            property var sun: weather.has ? weather.got.sun : null
                            onSunChanged: requestPaint()
                            onPaint: {
                                const ctx = getContext("2d");
                                ctx.reset();
                                if (!sun) return;
                                const ground = height * 0.72, l = 4, r = width - 4, rise = height * 0.56;
                                ctx.lineWidth = Math.max(1, Style.hairline);
                                ctx.strokeStyle = Theme.tint(0.22);
                                ctx.beginPath(); ctx.moveTo(0, ground); ctx.lineTo(width, ground); ctx.stroke();
                                ctx.beginPath(); ctx.moveTo(l, ground); ctx.quadraticCurveTo(width / 2, ground - rise * 2, r, ground); ctx.stroke();
                                const t = (sun.now_min - sun.rise_min) / Math.max(1, sun.set_min - sun.rise_min);
                                if (t < 0 || t > 1) return;
                                const x = l + (r - l) * t, y = ground - rise * 2 * 2 * t * (1 - t);
                                ctx.fillStyle = Theme.yellow;
                                ctx.beginPath(); ctx.arc(x, y, 4, 0, Math.PI * 2); ctx.fill();
                            }
                        }
                    }
                    Measure {
                        width: grid.cell
                        label: Words.tr("Rain")
                        value: weather.has ? Words.tr("{amount} today", { amount: weather.amount(weather.got.rain.today, weather.got.unit.rain) }) : ""
                        note: weather.has ? Words.tr("{chance}% chance · {amount} tomorrow", { chance: weather.got.rain.chance, amount: weather.amount(weather.got.rain.tomorrow, weather.got.unit.rain) }) : ""
                    }
                    Measure {
                        width: grid.cell
                        label: Words.tr("Ultraviolet")
                        value: weather.has ? weather.got.uv.now + " · " + weather.got.uv.words : ""
                        note: weather.has ? Words.tr("Up to {max} today, {when}", { max: weather.got.uv.max, when: weather.got.uv.top }) : ""
                    }
                    Measure {
                        width: grid.cell
                        label: Words.tr("Air")
                        value: weather.has ? Words.tr("{n}% humid", { n: weather.got.air.humidity }) : ""
                        note: weather.has ? weather.cap(weather.got.air.words) + " · " + Words.tr("dew point {n}°", { n: weather.degrees(weather.got.air.dew) }) : ""
                    }
                    Measure {
                        width: grid.cell
                        label: Words.tr("You can see")
                        value: weather.has ? weather.amount(weather.got.far.reach, weather.got.unit.far) : ""
                        note: weather.has ? weather.cap(weather.got.far.words) + " · " + Words.tr("{n}% cloud", { n: weather.got.now.cloud }) : ""
                    }
                    Measure {
                        width: grid.cell
                        label: Words.tr("Pressure")
                        value: weather.has ? weather.got.pressure.now + " hPa" : ""
                        note: weather.has ? weather.cap(weather.got.pressure.words) : ""
                    }
                    Measure {
                        width: grid.cell
                        label: Words.tr("Moon")
                        value: weather.has ? weather.cap(weather.got.moon.words) : ""
                        note: weather.has ? Words.tr("{n}% lit", { n: Math.round(weather.got.moon.lit * 100) }) : ""
                        // The moon as it is lit tonight: waxing lit on the right, waning on the left
                        ForecastDrawing {
                            anchors.fill: parent
                            antialiasing: true
                            property real phase: weather.has ? weather.got.moon.phase : 0
                            onPhaseChanged: requestPaint()
                            onPaint: {
                                const ctx = getContext("2d"), c = width / 2, r = width / 2 - 6;
                                ctx.reset();
                                ctx.fillStyle = Theme.tint(0.10);
                                ctx.beginPath(); ctx.arc(c, c, r, 0, Math.PI * 2); ctx.fill();
                                const side = phase <= 0.5 ? 1 : -1, bulge = Math.cos(2 * Math.PI * (phase <= 0.5 ? phase : 1 - phase)), n = 24;
                                ctx.fillStyle = Theme.withAlpha(Theme.foreground, 0.85);
                                ctx.beginPath();
                                for (let k = 0; k <= n; k++) { const t = -Math.PI / 2 + Math.PI * k / n; const x = c + side * r * Math.cos(t), y = c + r * Math.sin(t); if (k === 0) ctx.moveTo(x, y); else ctx.lineTo(x, y); }
                                for (let k = 0; k <= n; k++) { const t = Math.PI / 2 - Math.PI * k / n; ctx.lineTo(c + side * bulge * r * Math.cos(t), c + r * Math.sin(t)); }
                                ctx.closePath(); ctx.fill();
                            }
                        }
                    }
                }
            }
        }

        Text {
            visible: weather.has
            width: parent.width
            text: Words.tr("From Open-Meteo, asked at {time}", { time: weather.has ? weather.clockWord(Qt.formatTime(new Date(weather.got.fetched * 1000), "HH:mm")) : "" })
                + " by this computer's clock; the hours above are " + (weather.has ? weather.got.place : "") + "'s" + (weather.busy ? " · asking…" : "")
            color: weather.detailInk
            wrapMode: Text.WordWrap
            font.family: Style.uiFamily
            font.pixelSize: Style.caption
        }
    }
}
