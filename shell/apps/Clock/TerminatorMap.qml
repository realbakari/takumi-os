// The world, lit as it is now: land from Look/Land.js on a plain equirectangular grid, 78° north to 58° south,
// and night laid over it from the sun's real height at every place, fading through twilight (12° under the
// horizon is dark). The sun is drawn as a sun, a disc and its rays, where it stands overhead; each city is a dot tied to its name and time. Drag
// sideways, or scroll, to move the hour; a double press comes back to now. It paints when the minute
// changes, not every second.
import QtQuick
import "../Look"
import "../Look/Pins.js" as Pins
import "WorldData.js" as World
import "../Look/Land.js" as Land
import "../Look/Sun.js" as Sun

Item {
    id: map
    property int epochSec: 0
    property int scrubMinutes: 0
    property string homeCity: ""
    property var home: null               // { lat, lon } or null
    property var cities: []               // [{ city, label, lat, lon }], those without a place left out; label is what is written
    signal scrubChanged(int minutes)

    readonly property real north: 78
    readonly property real south: -58
    readonly property int minute: Math.floor(epochSec / 60)
    implicitHeight: Math.round(width * (north - south) / 360)

    onMinuteChanged: canvas.requestPaint()
    onCitiesChanged: canvas.requestPaint()
    onHomeChanged: canvas.requestPaint()
    onHomeCityChanged: canvas.requestPaint()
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
            ctx.reset();
            if (w <= 20 || h <= 20) return;

            var span = map.north - map.south;
            function px(lon) { return (lon + 180) / 360 * w; }
            function py(lat) { return (map.north - lat) / span * h; }

            ctx.save();
            ctx.beginPath();
            ctx.roundedRect(0, 0, w, h, Style.fieldRadius, Style.fieldRadius);
            ctx.clip();

            // The sea by day, a faint wash, so the night has something to darken; the land on it.
            ctx.fillStyle = Theme.tint(0.07);
            ctx.fillRect(0, 0, w, h);
            ctx.fillStyle = Theme.tint(0.22);
            ctx.beginPath();
            for (var r = 0; r < Land.RINGS.length; r++) {
                var ring = Land.RINGS[r];
                ctx.moveTo(px(ring[0] / 10), py(ring[1] / 10));
                for (var p = 2; p < ring.length; p += 2) ctx.lineTo(px(ring[p] / 10), py(ring[p + 1] / 10));
                ctx.closePath();
            }
            ctx.fill();

            // Night: the background laid back over both, in cells of two pixels, deeper as the sun sinks.
            // Six steps between the horizon and 12° under it; runs of one step in a column are one rectangle.
            var sub = Sun.subsolarPoint(map.epochSec);
            var rad = Math.PI / 180, cell = 2, steps = 6, dark = Math.sin(12 * rad);
            var rows = Math.ceil(h / cell), a = [], b = [];
            for (var j = 0; j < rows; j++) {
                var lat = (map.north - (j + 0.5) * cell / h * span) * rad;
                a.push(Math.sin(lat) * Math.sin(sub.lat * rad));
                b.push(Math.cos(lat) * Math.cos(sub.lat * rad));
            }
            var shade = [];
            for (var s = 1; s <= steps; s++) shade.push(Theme.withAlpha(Theme.background, 0.86 * s / steps));
            for (var x = 0; x < w; x += cell) {
                var c = Math.cos(((x + cell / 2) / w * 360 - 180 - sub.lon) * rad);
                var from = 0, level = -1;
                for (var k = 0; k <= rows; k++) {
                    var now = -1;
                    if (k < rows) {
                        var up = a[k] + b[k] * c;
                        now = up >= 0 ? 0 : Math.min(steps, Math.ceil(-up / dark * steps));
                    }
                    if (now !== level) {
                        if (level > 0) { ctx.fillStyle = shade[level - 1]; ctx.fillRect(x, from * cell, cell, (k - from) * cell); }
                        from = k; level = now;
                    }
                }
            }
            ctx.restore();

            // The sun, where it is overhead: a disc and eight short rays, in the foreground's ink. Colour here would
            // be a signal, and the sun is not waiting on anyone.
            var sx = px(sub.lon), sy = py(sub.lat), core = Style.spaceReal(3.5), rayFrom = Style.spaceReal(6), rayTo = Style.spaceReal(9);
            ctx.fillStyle = Theme.tint(0.85);
            ctx.beginPath(); ctx.arc(sx, sy, core, 0, Math.PI * 2); ctx.fill();
            ctx.strokeStyle = Theme.tint(0.7);
            ctx.lineWidth = Style.spaceReal(1.25);
            ctx.lineCap = "round";
            ctx.beginPath();
            for (var ray = 0; ray < 8; ray++) {
                var turn = ray * Math.PI / 4;
                ctx.moveTo(sx + Math.cos(turn) * rayFrom, sy + Math.sin(turn) * rayFrom);
                ctx.lineTo(sx + Math.cos(turn) * rayTo, sy + Math.sin(turn) * rayTo);
            }
            ctx.stroke();

            // Cities: a dot and, tied to it, the name and the time there at the hour shown (Look/Pins.js).
            // A name with no room anywhere near its dot is left out; the dot stays. The sun's rays are taken first,
            // so no name is written across them.
            ctx.font = "500 " + Style.micro + "px '" + Style.uiFamily + "'";
            var taken = [{ x: sx - rayTo - 1, y: sy - rayTo - 1, w: rayTo * 2 + 2, h: rayTo * 2 + 2 }];
            function pin(place, name, isHome, brief) {
                if (!place) return;
                var ink = isHome ? Theme.accent : Theme.foreground;
                Pins.pin(ctx, taken, w, h, px(place.lon), py(place.lat), name, { ink: ink, ground: Theme.background,
                    tie: Theme.withAlpha(ink, 0.45), dot: Style.spaceReal(isHome ? 3.5 : 2.5), gap: Style.space(14), tall: Style.micro + 2, brief: brief || "" });
            }
            var list = map.cities || [], every = map.home ? list.concat([map.home]) : list;
            for (var p = 0; p < every.length; p++) Pins.keep(taken, h, px(every[p].lon), py(every[p].lat), Style.spaceReal(every[p] === map.home ? 3.5 : 2.5));
            pin(map.home, map.homeCity, true);
            for (var i = 0; i < list.length; i++) pin(list[i], list[i].label || list[i].city, false, list[i].city);
        }
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.SizeHorCursor
        property real startX: 0
        property int startMinutes: 0
        function clamp(m) { return Math.max(-720, Math.min(720, m)); }

        onPressed: mouse => { startX = mouse.x; startMinutes = map.scrubMinutes; }
        onPositionChanged: mouse => {
            if (!pressed) return;
            // The sun goes west as the hour grows, so a drag to the left is later: the day follows the hand.
            var next = clamp(startMinutes - Math.round((mouse.x - startX) / Math.max(1, width) * 1440 / 15) * 15);
            if (next !== map.scrubMinutes) map.scrubChanged(next);
        }
        onDoubleClicked: map.scrubChanged(0)
        onWheel: wheel => map.scrubChanged(clamp(map.scrubMinutes + (wheel.angleDelta.y > 0 ? 30 : -30)))
    }
}
