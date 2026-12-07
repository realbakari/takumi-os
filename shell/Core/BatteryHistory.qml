// What used the battery, in Quick settings: the last 24 hours as one calm line (the percent; stretches on the
// charger in the accent, a break where the computer slept), then the time on battery since it was unplugged,
// how much of it the screen was on, the percent used and the average draw. Read from `takumi power history
// --json` (lib/power.sh, power_history_json), which takumi power battery feeds every two minutes. Which apps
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

    property var reading: null
    readonly property var points: reading ? reading.points : []
    readonly property var stretch: reading ? reading.stretch : null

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
        if (h === 0) return [[r, "min"]];
        return r === 0 ? [[h, "h"]] : [[h, "h"], [r, "min"]];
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
            text: "The history starts now: a reading every two minutes while the computer is awake."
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
            Label { anchors.left: parent.left; text: "24 h ago"; micro: true; dim: Style.textFaint }
            Label { anchors.right: parent.right; text: "Now"; micro: true; dim: Style.textFaint }
        }

        Label {
            visible: hist.reading !== null && hist.points.length >= 2 && hist.stretch === null
            width: parent.width; text: "Not on battery in the last day"
            font.pixelSize: Style.caption; dim: Style.textDim
        }

        // The figures: what each is on the left, the number on the right in tabular figures, its unit dimmer.
        Column {
            visible: hist.stretch !== null
            width: parent.width
            spacing: Style.stepSnug
            Repeater {
                model: hist.stretch === null ? [] : [
                    { what: hist.stretch.current ? "On battery since " + hist.clock(hist.stretch.since)
                                                 : "On battery " + hist.clock(hist.stretch.since) + " to " + hist.clock(hist.stretch.until),
                      value: hist.span(hist.stretch.battery) },
                    { what: "Screen on", value: hist.span(hist.stretch.screen) },
                    { what: "Used", value: [[hist.stretch.used, "%"]] },
                    { what: "Average draw", value: hist.stretch.watts >= 0 ? [[hist.stretch.watts.toFixed(1), "W"]] : [] }
                ].filter(f => f.value.length > 0)
                delegate: Item {
                    required property var modelData
                    width: parent.width; height: Style.body + Style.stepTight
                    Label {
                        anchors { left: parent.left; right: figure.left; rightMargin: Style.stepItem; verticalCenter: parent.verticalCenter }
                        text: modelData.what; font.pixelSize: Style.caption; dim: Style.textDim
                    }
                    Row {
                        id: figure
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        spacing: Style.stepTight
                        Repeater {
                            model: modelData.value
                            delegate: Row {
                                required property var modelData
                                spacing: Style.stepHair
                                Label { text: String(modelData[0]); elide: Text.ElideNone }
                                Label { text: modelData[1]; elide: Text.ElideNone; dim: Style.textMicro }
                            }
                        }
                    }
                }
            }
        }
    }
}
