// Borderless horological sweep dial directly on Theme.background (60 hairline ticks + accent sweep arc).
import QtQuick
import "../Look"

Item {
    id: dial
    property real progress: 0.0
    property bool active: false
    property string readout: "00:00"
    property string subtext: ""

    implicitWidth: Sizes.dialSize
    implicitHeight: Sizes.dialSize
    // Inside the track (the canvas draws it 26 px in from the edge): a smaller dial sets its figures smaller with it
    readonly property real inside: Math.min(width, height) - 52
    readonly property real fit: Math.max(0, Math.min(1, inside / (Sizes.dialSize - 52)))
    // A longer reading (the stopwatch's hundredths, an hour) is set smaller, so it keeps clear of the ring.
    readonly property int readoutSize: Math.round(Sizes.dialReadout * fit * Math.min(1, 6.4 / Math.max(1, readout.length)))

    onProgressChanged: canvas.requestPaint()
    onActiveChanged: canvas.requestPaint()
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
            if (w <= 16 || h <= 16) return;

            var cx = w / 2, cy = h / 2;
            var r = Math.min(w, h) / 2 - 8;

            // 60 hairline perimeter ticks (no heavy filled plate)
            for (var i = 0; i < 60; i++) {
                var ang = (i / 60) * Math.PI * 2 - Math.PI / 2;
                var cardinal = (i % 15 === 0);
                var major = (i % 5 === 0);
                var inner = r - (cardinal ? 10 : (major ? 6 : 3));
                var outer = r;
                ctx.strokeStyle = cardinal ? Theme.tint(0.40) : (major ? Theme.tint(0.20) : Theme.tint(0.08));
                ctx.lineWidth = cardinal ? 1.5 : 1;
                ctx.beginPath();
                ctx.moveTo(cx + Math.cos(ang) * inner, cy + Math.sin(ang) * inner);
                ctx.lineTo(cx + Math.cos(ang) * outer, cy + Math.sin(ang) * outer);
                ctx.stroke();
            }

            // Inner hairline track
            var arcR = r - 18;
            ctx.strokeStyle = Theme.tint(0.08);
            ctx.lineWidth = 2;
            ctx.beginPath();
            ctx.arc(cx, cy, arcR, 0, Math.PI * 2);
            ctx.stroke();

            // Active sweep arc
            var p = Math.max(0, Math.min(1, dial.progress));
            if (p > 0.001) {
                var startA = -Math.PI / 2;
                var endA = startA + p * Math.PI * 2;
                ctx.strokeStyle = dial.active ? Theme.accent : Theme.tint(0.28);
                ctx.lineWidth = 2.5;
                ctx.lineCap = "round";
                ctx.beginPath();
                ctx.arc(cx, cy, arcR, startA, endA);
                ctx.stroke();

                var bx = cx + Math.cos(endA) * arcR;
                var by = cy + Math.sin(endA) * arcR;
                ctx.fillStyle = dial.active ? Theme.accent : Theme.foreground;
                ctx.beginPath();
                ctx.arc(bx, by, 3.5, 0, Math.PI * 2);
                ctx.fill();
            }
        }
    }

    Column {
        anchors.centerIn: parent
        spacing: Style.stepTight

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: dial.readout
            color: dial.active ? Theme.foreground : Theme.tint(0.85)
            font.family: Style.uiFamily
            font.pixelSize: dial.readoutSize
            font.weight: Font.Normal
            font.features: { "tnum": 1 }
            font.letterSpacing: dial.readoutSize * Style.headingTracking
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            visible: dial.subtext !== ""
            width: Math.min(implicitWidth, dial.inside * 0.84)
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
            text: dial.subtext
            // Words under the figures are dim either way: the arc is what says it runs.
            color: Theme.tint(Style.textDim)
            font.family: Style.uiFamily
            font.pixelSize: Style.caption
        }
    }
}
