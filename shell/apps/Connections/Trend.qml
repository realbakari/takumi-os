// How many connections there were at each reading, the oldest at the left, now at the right.
// The line stands on zero, so its height is the number and not its change.
import QtQuick
import "../Look"

Item {
    id: trend
    property var points: []
    property int room: 100                 // how many readings fit across
    readonly property int most: points.reduce((m, p) => Math.max(m, p), 1)
    onPointsChanged: canvas.requestPaint()
    Connections {
        target: Theme
        function onRevisionChanged() { canvas.requestPaint(); }
    }
    Canvas {
        id: canvas
        anchors.fill: parent
        onPaint: {
            var ctx = getContext("2d"), w = width, h = height, pts = trend.points;
            ctx.reset();
            if (w <= 4 || h <= 4) return;
            ctx.strokeStyle = Theme.tint(0.08); ctx.lineWidth = 1;
            ctx.beginPath(); ctx.moveTo(0, h - 0.5); ctx.lineTo(w, h - 0.5); ctx.stroke();
            if (pts.length < 1) return;
            var step = w / Math.max(1, trend.room - 1), from = w - (pts.length - 1) * step, top = 3;
            function px(i) { return from + i * step; }
            function py(v) { return h - 1 - v / trend.most * (h - 1 - top); }
            // The readings as steps, a faint wash under them down to zero, and the newest as a dot at the
            // right: grey, since nothing here waits on you or has failed.
            ctx.beginPath(); ctx.moveTo(px(0), py(pts[0]));
            for (var i = 1; i < pts.length; i++) { ctx.lineTo(px(i), py(pts[i - 1])); ctx.lineTo(px(i), py(pts[i])); }
            ctx.lineTo(w, py(pts[pts.length - 1]));
            ctx.strokeStyle = Theme.tint(0.55); ctx.lineWidth = 1.5; ctx.lineJoin = "round";
            ctx.stroke();
            ctx.lineTo(w, h - 1); ctx.lineTo(px(0), h - 1); ctx.closePath();
            ctx.fillStyle = Theme.tint(0.06);
            ctx.fill();
            ctx.fillStyle = Theme.tint(0.8);
            ctx.beginPath(); ctx.arc(w - 2.5, py(pts[pts.length - 1]), 2.5, 0, Math.PI * 2); ctx.fill();
        }
    }
}
