// How long a sign-in code has left, as a ring that empties; in its last five seconds it takes the waiting colour.
import QtQuick
import "../Look"

Item {
    id: ring
    property int remaining: 30
    property int period: 30
    readonly property bool urgent: remaining <= 5
    readonly property real progress: Math.max(0, Math.min(1, remaining / Math.max(1, period)))

    implicitWidth: Sizes.ringSize
    implicitHeight: Sizes.ringSize

    onRemainingChanged: canvas.requestPaint()
    onPeriodChanged: canvas.requestPaint()
    Connections {
        target: Theme
        function onRevisionChanged() { canvas.requestPaint(); }
    }

    Canvas {
        id: canvas
        anchors.fill: parent
        onPaint: {
            var ctx = getContext("2d");
            var w = width, h = height;
            ctx.clearRect(0, 0, w, h);
            if (w <= 4 || h <= 4) return;
            var cx = w / 2, cy = h / 2;
            var r = Math.min(w, h) / 2 - 2.5;

            ctx.strokeStyle = Theme.tint(0.10);
            ctx.lineWidth = 2;
            ctx.beginPath();
            ctx.arc(cx, cy, r, 0, Math.PI * 2);
            ctx.stroke();

            var startA = -Math.PI / 2;
            var endA = startA + ring.progress * Math.PI * 2;
            ctx.strokeStyle = ring.urgent ? Theme.waiting : Theme.accent;
            ctx.lineWidth = 2;
            ctx.lineCap = "round";
            ctx.beginPath();
            ctx.arc(cx, cy, r, startA, endA);
            ctx.stroke();
        }
    }
}
