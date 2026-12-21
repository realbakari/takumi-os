// What the battery held over the months: its health, once a day (takumi power battery keeps the samples), as one
// grey line from the first sample to now. A hairline marks what it held new, a fainter one 70%, where takumi doctor
// says it lasts noticeably less. The newest sample is a dot. Drawn once per answer; nothing moves.
import QtQuick
import QtQuick.Shapes
import "../Look"
import "../Parts"

Item {
    id: trend
    property var points: []              // [[epoch, health %, Wh]], oldest first
    implicitHeight: Sizes.chart
    readonly property real low: {
        let m = 100;
        for (const p of points) m = Math.min(m, p[1]);
        return Math.max(0, Math.min(60, Math.floor((m - 5) / 10) * 10));
    }
    readonly property real first: points.length ? points[0][0] : 0
    readonly property real last: points.length ? points[points.length - 1][0] : 0
    readonly property real plotTop: Style.stepItem
    readonly property real plotBottom: height - Style.stepRegion
    function xAt(t) { return last > first ? (t - first) / (last - first) * (width - Sizes.dot) + Sizes.dot / 2 : width / 2; }
    function yAt(h) { return plotTop + (100 - Math.min(100, h)) / (100 - low) * (plotBottom - plotTop); }
    function monthWords(t) {
        const d = new Date(t * 1000);
        return Words.locale.monthName(d.getMonth(), Locale.ShortFormat) + " " + d.getFullYear();
    }
    readonly property string path: {
        let s = "";
        for (let i = 0; i < points.length; i++) s += (i ? " L " : "M ") + xAt(points[i][0]).toFixed(1) + " " + yAt(points[i][1]).toFixed(1);
        return s;
    }
    Accessible.role: Accessible.Graphic
    Accessible.name: points.length >= 2 ? Words.tr("Battery health from {from}% in {month} to {now}% now", { from: points[0][1], month: monthWords(first), now: points[points.length - 1][1] }) : ""

    // When new, and 70%.
    Rectangle { x: 0; width: parent.width; y: trend.yAt(100); height: Style.hairline; color: Theme.tint(Style.lineHair) }
    Label { anchors.right: parent.right; y: trend.yAt(100) - height - Style.stepHair; text: Words.tr("When new"); micro: true; dim: Style.textFaint }
    Rectangle { x: 0; width: parent.width; y: trend.yAt(70); height: Style.hairline; color: Theme.tint(Style.lineHighlight); visible: trend.low < 70 }
    Label { anchors.right: parent.right; y: trend.yAt(70) - height - Style.stepHair; text: "70%"; micro: true; dim: Style.textFaint; visible: trend.low < 70 }

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        visible: trend.points.length >= 2
        ShapePath {
            strokeColor: Theme.withAlpha(Theme.foreground, Style.textDim)
            strokeWidth: 1.6
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            PathSvg { path: trend.path || "M 0 0" }
        }
    }
    Rectangle {
        visible: trend.points.length >= 1
        width: Sizes.dot; height: width; radius: width / 2
        x: trend.xAt(trend.last) - width / 2
        y: trend.points.length ? trend.yAt(trend.points[trend.points.length - 1][1]) - height / 2 : 0
        color: Theme.foreground
    }
    Label {
        anchors { left: parent.left; bottom: parent.bottom }
        text: trend.points.length ? trend.monthWords(trend.first) : ""
        micro: true
    }
    Label {
        anchors { right: parent.right; bottom: parent.bottom }
        text: Words.tr("Now")
        micro: true
    }
}
