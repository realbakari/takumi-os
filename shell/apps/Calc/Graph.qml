// Inline precision vector grapher for f(x) lines in Calculator.
// Draws hairline axes, glowing Theme.accent curve, and interactive hover crosshair.
import QtQuick
import "../Look"
import "Engine.js" as Engine

Rectangle {
    id: graph
    property string expr: ""
    property var scopeData: ({})
    property bool degrees: false     // the sheet's angles: sin(x) over degrees
    property real xMin: -10
    property real xMax: 10
    property real hoverNorm: -1
    property string probeLabel: ""

    radius: Style.fieldRadius
    color: Theme.surface
    border.width: Style.hairline
    border.color: Theme.tint(0.10)
    clip: true

    onExprChanged: canvas.requestPaint()
    onScopeDataChanged: canvas.requestPaint()
    onDegreesChanged: canvas.requestPaint()
    onXMinChanged: canvas.requestPaint()
    onXMaxChanged: canvas.requestPaint()
    onHoverNormChanged: canvas.requestPaint()
    Connections {
        target: Theme
        function onRevisionChanged() { canvas.requestPaint(); }
    }

    Canvas {
        id: canvas
        anchors.fill: parent
        anchors.topMargin: caption.height + Style.stepItem * 2
        onPaint: {
            var ctx = getContext("2d");
            var w = width, h = height;
            ctx.clearRect(0, 0, w, h);
            if (w <= 4 || h <= 4 || !graph.expr) return;

            // An odd sample count includes x=0, so a pole there breaks the curve.
            var pts = Engine.sampleGraph(graph.expr, graph.scopeData || {}, graph.xMin, graph.xMax, 2 * Math.max(48, Math.round(w / 4)) + 1, graph.degrees);
            var yMin = Infinity, yMax = -Infinity;
            for (var i = 0; i < pts.length; i++) {
                var py = pts[i].y;
                if (py !== null && isFinite(py) && Math.abs(py) < 1e9) {
                    if (py < yMin) yMin = py;
                    if (py > yMax) yMax = py;
                }
            }
            if (!isFinite(yMin) || !isFinite(yMax)) { yMin = -5; yMax = 5; }
            if (Math.abs(yMax - yMin) < 1e-6) { yMin -= 2; yMax += 2; }
            var pad = (yMax - yMin) * 0.14;
            yMin -= pad; yMax += pad;

            function toX(v) { return ((v - graph.xMin) / (graph.xMax - graph.xMin)) * w; }
            function toY(v) { return h - ((v - yMin) / (yMax - yMin)) * h; }

            // Subtle grid & zero axes
            ctx.strokeStyle = Theme.tint(0.08);
            ctx.lineWidth = 1;
            if (graph.xMin < 0 && graph.xMax > 0) {
                var zx = Math.round(toX(0)) + 0.5;
                ctx.beginPath(); ctx.moveTo(zx, 0); ctx.lineTo(zx, h); ctx.stroke();
            }
            if (yMin < 0 && yMax > 0) {
                var zy = Math.round(toY(0)) + 0.5;
                ctx.beginPath(); ctx.moveTo(0, zy); ctx.lineTo(w, zy); ctx.stroke();
            }

            // Soft accent fill under curve toward y=0
            var zeroY = Math.max(0, Math.min(h, toY(0)));
            var grad = ctx.createLinearGradient(0, 0, 0, h);
            grad.addColorStop(0, Theme.accentTint(0.16));
            grad.addColorStop(1, Theme.accentTint(0.0));
            ctx.fillStyle = grad;
            ctx.beginPath();
            var started = false, lastX = 0;
            for (var f = 0; f < pts.length; f++) {
                if (pts[f].y === null || !isFinite(pts[f].y)) {
                    if (started) { ctx.lineTo(lastX, zeroY); ctx.closePath(); started = false; }
                    continue;
                }
                var fx = toX(pts[f].x), fy = toY(pts[f].y);
                if (!started) { ctx.moveTo(fx, zeroY); ctx.lineTo(fx, fy); started = true; }
                else ctx.lineTo(fx, fy);
                lastX = fx;
            }
            if (started) { ctx.lineTo(lastX, zeroY); ctx.closePath(); }
            ctx.fill();

            // Crisp curve stroke
            ctx.strokeStyle = Theme.accent;
            ctx.lineWidth = 2;
            ctx.lineJoin = "round";
            ctx.beginPath();
            var penDown = false;
            var prevY = 0;
            for (var c = 0; c < pts.length; c++) {
                var cyVal = pts[c].y;
                if (cyVal === null || !isFinite(cyVal)) { penDown = false; continue; }
                var cx = toX(pts[c].x), cy = toY(cyVal);
                if (penDown && Math.abs(cy - prevY) > h * 0.9) penDown = false;
                if (!penDown) { ctx.moveTo(cx, cy); penDown = true; }
                else ctx.lineTo(cx, cy);
                prevY = cy;
            }
            ctx.stroke();

            // Hover crosshair & coordinate probe
            if (graph.hoverNorm >= 0 && graph.hoverNorm <= 1 && pts.length > 0) {
                var idx = Math.max(0, Math.min(pts.length - 1, Math.round(graph.hoverNorm * (pts.length - 1))));
                var hp = pts[idx];
                if (hp && hp.y !== null && isFinite(hp.y)) {
                    var hx = toX(hp.x), hy = toY(hp.y);
                    ctx.strokeStyle = Theme.tint(0.22);
                    ctx.lineWidth = 1;
                    ctx.beginPath(); ctx.moveTo(hx, 0); ctx.lineTo(hx, h); ctx.stroke();
                    ctx.fillStyle = Theme.accent;
                    ctx.beginPath(); ctx.arc(hx, hy, 4, 0, Math.PI * 2); ctx.fill();
                    ctx.strokeStyle = Theme.background;
                    ctx.lineWidth = 1.5;
                    ctx.stroke();
                    graph.probeLabel = "x = " + hp.x.toFixed(2) + "   y = " + Engine.formatNumber(hp.y);
                } else {
                    graph.probeLabel = "";
                }
            } else {
                graph.probeLabel = "";
            }
        }
    }

    // Top-left expression & range tag
    Row {
        id: caption
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: Style.stepItem
        spacing: Style.stepItem
        visible: graph.probeLabel === ""

        Text {
            width: Math.max(0, Math.min(implicitWidth, caption.width - range.width - caption.spacing))
            elide: Text.ElideRight
            text: "y = " + graph.expr
            color: Theme.accent
            font.family: Style.monoFamily
            font.pixelSize: Style.caption
            font.weight: 500
        }
        Text {
            id: range
            text: "[" + graph.xMin + ", " + graph.xMax + "]"
            color: Theme.withAlpha(Theme.foreground, Style.textDim)
            font.family: Style.monoFamily
            font.pixelSize: Style.micro
        }
    }

    // Top-right live coordinate probe
    Text {
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: Style.stepItem
        text: graph.probeLabel
        color: Theme.foreground
        font.family: Style.monoFamily
        font.pixelSize: Style.caption
        visible: graph.probeLabel !== ""
    }

    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        onPositionChanged: mouse => { graph.hoverNorm = Math.max(0, Math.min(1, mouse.x / Math.max(1, width))); }
        onExited: graph.hoverNorm = -1
        onWheel: wheel => {
            var factor = wheel.angleDelta.y > 0 ? 0.8 : 1.25;
            var span = Math.max(1, Math.min(1000, (graph.xMax - graph.xMin) * factor));
            var mid = (graph.xMin + graph.xMax) / 2;
            graph.xMin = Math.round((mid - span / 2) * 10) / 10;
            graph.xMax = Math.round((mid + span / 2) * 10) / 10;
        }
    }
}
