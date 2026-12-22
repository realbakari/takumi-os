// What used the battery, in Quick settings: the last 24 hours as one calm line (the percent; stretches on the
// charger in the accent, a break where the computer slept), then the time on battery since it was unplugged,
// how much of it the screen was on, the percent used and the average draw; the last sleep and what it took;
// the battery's health against new, its cycles, and where charging stops (a press changes it, with the
// password). Read from `takumi power history --json` (lib/power.sh, power_history_json), which takumi power
// battery feeds every two minutes. Which apps
// drew the power is not shown: the battery measures the whole computer, not one app. See docs/power.md.
import QtQuick
import QtQuick.Shapes
import Quickshell.Io
import "../Look"
import "../Parts"

Item {
    id: hist
    property bool active: false
    implicitHeight: column.implicitHeight

    property var core: null
    property var reading: null
    readonly property var points: reading ? reading.points : []
    readonly property var stretch: reading ? reading.stretch : null
    readonly property var slept: reading ? (reading.slept ?? null) : null
    readonly property var cell: reading ? (reading.cell ?? null) : null

    onActiveChanged: if (active) read()
    function read() { if (!reader.running) reader.running = true; }
    Timer { interval: 60000; repeat: true; running: hist.active; onTriggered: hist.read() }
    Process {
        id: reader
        command: ["takumi", "power", "history", "--json"]
        stdout: StdioCollector {
            onStreamFinished: { try { hist.reading = JSON.parse(this.text); } catch (e) {} }
        }
    }

    // A duration as figures and their units: 190 is [[3, "h"], [10, "min"]]; 120 is [[2, "h"]].
    function span(m) {
        const h = Math.floor(m / 60), r = m % 60;
        if (h === 0) return [[r, Words.tr("min")]];
        return r === 0 ? [[h, Words.tr("h")]] : [[h, Words.tr("h")], [r, Words.tr("min")]];
    }
    function clock(epoch) { return Style.formatTime(new Date(epoch * 1000)); }

    // The line, as SVG path strings for the drawing below: x is the hour of the day just gone, y the percent.
    // A gap (asleep or off) lifts the pen; a stretch is drawn in the accent when it starts on the charger.
    function path(w, h, charging) {
        let d = "", pen = false;
        for (let i = 1; i < points.length; i++) {
            const a = points[i - 1], b = points[i];
            if (b[3] === 1 || (a[2] === 1) !== charging) { pen = false; continue; }
            const ax = w * (1 - a[0] / 1440), ay = h * (1 - a[1] / 100);
            const bx = w * (1 - b[0] / 1440), by = h * (1 - b[1] / 100);
            if (!pen) d += "M" + ax.toFixed(1) + " " + ay.toFixed(1);
            d += " L" + bx.toFixed(1) + " " + by.toFixed(1);
            pen = true;
        }
        return d;
    }

    Column {
        id: column
        width: parent.width
        spacing: Style.stepGroup

        Label {
            visible: hist.reading !== null && hist.points.length < 2
            width: parent.width; wrapMode: Text.WordWrap
            text: Words.tr("The history starts now: a reading every two minutes while the computer is awake.")
            font.pixelSize: Style.caption; dim: Style.textDim
        }

        // The day just gone. The pen lifts where the computer slept; the last reading is a dot.
        Item {
            id: chart
            visible: hist.points.length >= 2
            width: parent.width; height: Style.historyHeight
            readonly property real lineW: Style.spaceReal(1.6)
            Rectangle { y: parent.height - height; width: parent.width; height: Style.hairline; color: Theme.tint(Style.lineHair) }
            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    strokeColor: Theme.tint(Style.textDim); strokeWidth: chart.lineW; fillColor: "transparent"
                    capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
                    PathSvg { path: hist.path(chart.width, chart.height, false) }
                }
                ShapePath {
                    strokeColor: Theme.accent; strokeWidth: chart.lineW; fillColor: "transparent"
                    capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
                    PathSvg { path: hist.path(chart.width, chart.height, true) }
                }
            }
            Rectangle {
                readonly property var last: hist.points.length ? hist.points[hist.points.length - 1] : [0, 0, 0, 0]
                width: Style.space(6); height: width; radius: width / 2
                x: chart.width * (1 - last[0] / 1440) - width / 2
                y: chart.height * (1 - last[1] / 100) - height / 2
                color: last[2] === 1 ? Theme.accent : Theme.foreground
            }
        }
        Item {
            visible: chart.visible
            width: parent.width; height: Style.micro + Style.stepTight
            Label { anchors.left: parent.left; text: Words.tr("24 h ago"); micro: true; dim: Style.textFaint }
            Label { anchors.right: parent.right; text: Words.tr("Now"); micro: true; dim: Style.textFaint }
        }

        Label {
            visible: hist.reading !== null && hist.points.length >= 2 && hist.stretch === null
            width: parent.width; text: Words.tr("Not on battery in the last day")
            font.pixelSize: Style.caption; dim: Style.textDim
        }

        // The figures: what each is on the left, the number on the right in tabular figures, its unit dimmer.
        Column {
            visible: hist.stretch !== null
            width: parent.width
            spacing: Style.stepSnug
            Repeater {
                model: hist.stretch === null ? [] : [
                    { what: hist.stretch.current ? Words.tr("On battery since {time}", { time: hist.clock(hist.stretch.since) })
                                                 : Words.tr("On battery {from} to {until}", { from: hist.clock(hist.stretch.since), until: hist.clock(hist.stretch.until) }),
                      value: hist.span(hist.stretch.battery) },
                    { what: Words.tr("Screen on"), value: hist.span(hist.stretch.screen) },
                    { what: Words.tr("Used"), value: [[hist.stretch.used, "%"]] },
                    { what: Words.tr("Average draw"), value: hist.stretch.watts >= 0 ? [[Words.figure(hist.stretch.watts, 1), "W"]] : [] }
                ].filter(f => f.value.length > 0)
                delegate: Figure {
                    required property var modelData
                    width: parent.width; what: modelData.what; figures: modelData.value
                }
            }
        }

        // The last sleep that ended within the day: how long, and what it took from the battery. A shutdown
        // looks the same in the history, so the words say both.
        Column {
            visible: hist.slept !== null
            width: parent.width
            spacing: Style.stepSnug
            Figure {
                width: parent.width
                what: hist.slept ? Words.tr("Asleep or off {from} to {until}", { from: hist.clock(hist.slept.from), until: hist.clock(hist.slept.until) }) : ""
                figures: hist.slept ? hist.span(hist.slept.minutes) : []
            }
            Figure {
                visible: hist.slept !== null
                width: parent.width
                what: hist.slept && hist.slept.used < 0 ? Words.tr("On the charger meanwhile") : Words.tr("Used while asleep")
                figures: hist.slept && hist.slept.used >= 0 ? [[hist.slept.used, "%"]] : []
            }
        }

        // The battery itself: how much it holds against new, its cycles, and where charging stops.
        Rectangle { visible: hist.cell !== null; width: parent.width; height: Style.hairline; color: Theme.tint(Style.lineHair) }
        Column {
            visible: hist.cell !== null
            width: parent.width
            spacing: Style.stepSnug
            Figure {
                visible: hist.cell !== null && hist.cell.health >= 0
                width: parent.width
                what: hist.cell && hist.cell.wh >= 0 ? Words.tr("Health · holds {now} of {design} Wh", { now: Words.figure(hist.cell.wh, 1), design: Words.figure(hist.cell.design, 1) }) : Words.tr("Health")
                figures: hist.cell ? [[hist.cell.health, "%"]] : []
            }
            Figure {
                visible: hist.cell !== null && hist.cell.cycles >= 0
                width: parent.width
                what: Words.tr("Charge cycles")
                figures: hist.cell ? [[hist.cell.cycles, ""]] : []
            }
        }

        // Where charging stops, on a laptop that can hold its battery below full. Changing it is the computer's,
        // so it asks for the password in the Core (takumi power charge-limit, a conversation). Held, the one verb is
        // "Charge to full once" for a long day away: the limit comes back by itself the first time the charger is
        // unplugged (takumi-charge-once.service). While it is lifted, the verb puts it back now. Charging to 100%
        // for good is the Palette's "Let the battery charge to 100%".
        Item {
            id: limit
            visible: hist.cell !== null && hist.cell.limit > 0
            readonly property bool once: hist.cell !== null && hist.cell.once === true
            readonly property bool held: hist.cell !== null && !once && hist.cell.limit > 0 && hist.cell.limit < 100
            readonly property int kept: hist.cell !== null && hist.cell.kept > 0 ? hist.cell.kept : 80
            readonly property string want: once ? String(kept) : held ? "once" : "80"
            width: parent.width; height: Math.max(limitWords.implicitHeight, limitButton.height)
            Column {
                id: limitWords
                anchors { left: parent.left; right: limitButton.left; rightMargin: Style.stepItem; verticalCenter: parent.verticalCenter }
                Label {
                    width: parent.width; font.pixelSize: Style.caption
                    wrapMode: Text.WordWrap
                    text: limit.once ? Words.tr("Charging to 100% this once") : limit.held ? Words.tr("Charging stops at {percent}%", { percent: hist.cell.limit }) : Words.tr("Charges to 100%")
                }
                Label {
                    width: parent.width; wrapMode: Text.WordWrap; font.pixelSize: Style.caption; dim: Style.textMicro
                    text: limit.once ? Words.tr("Back to {percent}% when you unplug", { percent: limit.kept })
                        : limit.held ? Words.tr("So the battery lasts more years") : Words.tr("Stopping at 80% makes the battery last more years")
                }
            }
            Pressable {
                id: limitButton
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                width: limitLabel.implicitWidth + Style.space(18); height: Style.space(26); radius: height / 2
                accessibleName: limitLabel.text; raised: true; rim: false
                color: pressed ? Theme.tint(Style.fillPressed) : hovered ? Theme.tint(Style.fillRest + Style.fillHover) : Theme.tint(Style.fillRest)
                onClicked: {
                    if (!hist.core) return;
                    const w = limit.want;
                    hist.core.converse({ id: "power:charge:" + w,
                                         title: w === "once" ? Words.tr("Charge the battery to full once") : Words.tr("Keep the battery at {percent}%", { percent: w }),
                                         subtitle: w === "once" ? Words.tr("For a long day away · back to {percent}% when you unplug", { percent: limit.kept }) : Words.tr("So it lasts more years"),
                                         icon: "battery", kind: "Power", converse: true, run: ["takumi", "power", "charge-limit", w] });
                }
                Label {
                    id: limitLabel; anchors.centerIn: parent; font.pixelSize: Style.caption; elide: Text.ElideNone
                    text: limit.once ? Words.tr("Keep at {percent}% now", { percent: limit.kept }) : limit.held ? Words.tr("Charge to full once") : Words.tr("Stop at 80%")
                }
            }
        }
    }
}
