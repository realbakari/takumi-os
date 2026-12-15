// The world, edge to edge, with places on it and, when it is given a here, a line from here to each place:
// thicker with a place's count, on the accent for the places that are lit. Shared by Connections (where this
// computer is talking to) and People (where everyone is). Land from Look/Land.js on a plain
// equirectangular grid, 78° north to 58° south, over a faint grid of thirty degrees with the longitudes
// written along the foot. It fills its width; with less height than that needs, the far north and south are
// cut evenly. Each place's words are tied to its point by a short line (Look/Pins.js), and laid over no
// other point: a name with no room left is dropped and its point stays. Each line is the
// shortest way over the globe, which on a flat map bends toward the poles and, across the Pacific, leaves by
// one edge and comes back by the other. Night lies over the land where it is night now (Look/Sun.js),
// redrawn every five minutes. It paints when what it is given changes, not on a clock of its own.
import QtQuick
import "../Look"
import "../Look/Pins.js" as Pins
import "../Look/Land.js" as Land
import "../Look/Sun.js" as Sun

Item {
    id: map
    property var here: null                // { city, lat, lon } or null
    property var spots: []                 // [{ lat, lon, label, count, lit }]: count thickens its line, lit puts it on the accent
    property bool picking: false           // something is picked: what is not lit steps back
    property real night: 0.55              // how dark the night is at its darkest
    property int nightEvery: 300000        // milliseconds between two drawings of the night

    readonly property real north: 78
    readonly property real south: -58
    readonly property real shape: (north - south) / 360

    onHereChanged: canvas.requestPaint()
    onSpotsChanged: canvas.requestPaint()
    onPickingChanged: canvas.requestPaint()
    Connections {
        target: Theme
        function onRevisionChanged() { canvas.requestPaint(); }
    }

    Timer { interval: map.nightEvery; repeat: true; running: map.visible; onTriggered: canvas.requestPaint() }
    Canvas {
        id: canvas
        anchors.fill: parent
        onPaint: {
            var ctx = getContext("2d"), w = width, h = height;
            ctx.reset();
            if (w <= 20 || h <= 20) return;
            var span = map.north - map.south, tall0 = w * map.shape, top0 = (h - tall0) / 2;
            function px(lon) { return (lon + 180) / 360 * w; }
            function py(lat) { return top0 + (map.north - lat) / span * tall0; }

            ctx.save();
            // The grid: a line every thirty degrees, the equator a little firmer.
            ctx.lineWidth = 1;
            for (var lon = -150; lon <= 150; lon += 30) {
                ctx.strokeStyle = Theme.tint(0.045);
                ctx.beginPath(); ctx.moveTo(Math.round(px(lon)) + 0.5, 0); ctx.lineTo(Math.round(px(lon)) + 0.5, h); ctx.stroke();
            }
            for (var lat = 60; lat >= -30; lat -= 30) {
                ctx.strokeStyle = Theme.tint(lat === 0 ? 0.08 : 0.045);
                ctx.beginPath(); ctx.moveTo(0, Math.round(py(lat)) + 0.5); ctx.lineTo(w, Math.round(py(lat)) + 0.5); ctx.stroke();
            }
            ctx.fillStyle = Theme.tint(0.15);
            ctx.beginPath();
            for (var r = 0; r < Land.RINGS.length; r++) {
                var ring = Land.RINGS[r];
                ctx.moveTo(px(ring[0] / 10), py(ring[1] / 10));
                for (var p = 2; p < ring.length; p += 2) ctx.lineTo(px(ring[p] / 10), py(ring[p + 1] / 10));
                ctx.closePath();
            }
            ctx.fill();
            // Night: the background laid back over the land, deeper as the sun sinks, in cells of three pixels.
            // Six steps between the horizon and 12° under it; a run of one step down a column is one rectangle.
            var sub = Sun.subsolarPoint(Date.now() / 1000), rad = Math.PI / 180, cell = 3, steps = 6, dark = Math.sin(12 * rad);
            var rows = Math.ceil(h / cell), sa = [], sb = [], shade = [];
            for (var j = 0; j < rows; j++) {
                var la = (map.north - ((j + 0.5) * cell - top0) / tall0 * span) * rad;
                sa.push(Math.sin(la) * Math.sin(sub.lat * rad));
                sb.push(Math.cos(la) * Math.cos(sub.lat * rad));
            }
            for (var st = 1; st <= steps; st++) shade.push(Theme.withAlpha(Theme.background, map.night * st / steps));
            for (var x = 0; x < w; x += cell) {
                var c = Math.cos(((x + cell / 2) / w * 360 - 180 - sub.lon) * rad), from = 0, level = -1;
                for (var k2 = 0; k2 <= rows; k2++) {
                    var now = -1;
                    if (k2 < rows) { var up = sa[k2] + sb[k2] * c; now = up >= 0 ? 0 : Math.min(steps, Math.ceil(-up / dark * steps)); }
                    if (now !== level) {
                        if (level > 0) { ctx.fillStyle = shade[level - 1]; ctx.fillRect(x, from * cell, cell, (k2 - from) * cell); }
                        from = k2; level = now;
                    }
                }
            }
            // The longitudes, along the foot.
            ctx.font = "500 " + Style.micro + "px '" + Style.monoFamily + "'";
            ctx.textBaseline = "alphabetic";
            ctx.fillStyle = Theme.withAlpha(Theme.foreground, Style.textFaint * 0.6);
            for (var mark = -120; mark <= 120; mark += 60) ctx.fillText(mark, px(mark) + Style.stepTight, h - Style.stepTight);
            ctx.restore();

            var spots = map.spots || [], picked = map.picking;
            function lit(s) { return s.lit === true; }
            // The lines, the quiet ones first so the picked program's lie on top. Each is the great circle
            // between the two places, walked in forty steps; a step that jumps the map's edge lifts the pen.
            function way(a, b) {
                var p1 = a.lat * rad, l1 = a.lon * rad, p2 = b.lat * rad, l2 = b.lon * rad;
                var d = 2 * Math.asin(Math.sqrt(Math.pow(Math.sin((p2 - p1) / 2), 2) + Math.cos(p1) * Math.cos(p2) * Math.pow(Math.sin((l2 - l1) / 2), 2)));
                var pts = [], n = 40;
                if (d < 0.0001) return [a, b];
                for (var i = 0; i <= n; i++) {
                    var f = i / n, A = Math.sin((1 - f) * d) / Math.sin(d), B = Math.sin(f * d) / Math.sin(d);
                    var X = A * Math.cos(p1) * Math.cos(l1) + B * Math.cos(p2) * Math.cos(l2);
                    var Y = A * Math.cos(p1) * Math.sin(l1) + B * Math.cos(p2) * Math.sin(l2);
                    var Z = A * Math.sin(p1) + B * Math.sin(p2);
                    pts.push({ lat: Math.atan2(Z, Math.sqrt(X * X + Y * Y)) / rad, lon: Math.atan2(Y, X) / rad });
                }
                return pts;
            }
            if (map.here) {
                for (var pass = 0; pass < 2; pass++) {
                    for (var i = 0; i < spots.length; i++) {
                        var s = spots[i], on = lit(s);
                        if ((pass === 1) !== on) continue;
                        var pts = way(map.here, s);
                        ctx.strokeStyle = on ? Theme.accent : Theme.tint(picked ? 0.14 : 0.5);
                        ctx.lineWidth = Math.min(4, 1 + Math.log(Math.max(1, s.count || 1)) / Math.LN2 * 0.75);
                        ctx.lineCap = "round"; ctx.lineJoin = "round";
                        ctx.beginPath(); ctx.moveTo(px(pts[0].lon), py(pts[0].lat));
                        for (var g = 1; g < pts.length; g++) {
                            if (Math.abs(pts[g].lon - pts[g - 1].lon) > 180) ctx.moveTo(px(pts[g].lon), py(pts[g].lat));
                            else ctx.lineTo(px(pts[g].lon), py(pts[g].lat));
                        }
                        ctx.stroke();
                    }
                }
            }

            // The places: a dot, the country and how many, tied by a hairline (Look/Pins.js).
            ctx.font = "500 " + Style.caption + "px '" + Style.uiFamily + "'";
            // Every point's room is taken before any name looks for its own, so no name is laid over a point
            // drawn after it.
            var taken = [], dotRoom = Style.spaceReal(3.5) + 3;
            function hold(lat, lon) {
                var x = px(lon), y = Math.max(4, Math.min(h - 4, py(lat)));
                taken.push({ x: x - dotRoom, y: y - dotRoom, w: dotRoom * 2, h: dotRoom * 2 });
            }
            if (map.here) hold(map.here.lat, map.here.lon);
            for (var d = 0; d < spots.length; d++) hold(spots[d].lat, spots[d].lon);
            function pin(lat, lon, name, ink, dot) {
                Pins.pin(ctx, taken, w, h, px(lon), py(lat), name, { ink: ink, ground: Theme.background, tie: Theme.withAlpha(ink, 0.45),
                    dot: dot, gap: Style.space(16), tall: Style.caption + 2 });
            }
            if (map.here) {
                ctx.strokeStyle = Theme.accentTint(0.5); ctx.lineWidth = 1;
                ctx.beginPath(); ctx.arc(px(map.here.lon), py(map.here.lat), Style.spaceReal(9), 0, Math.PI * 2); ctx.stroke();
                pin(map.here.lat, map.here.lon, map.here.city, Theme.accent, Style.spaceReal(3.5));
            }
            // Lit first, then the biggest, then north to south: a name above takes its line before the one
            // under it, so in a cluster the names fall in the order of their points and their ties do not cross.
            var order = spots.slice().sort(function(a, b) { return (lit(b) ? 1 : 0) - (lit(a) ? 1 : 0) || (b.count || 1) - (a.count || 1) || b.lat - a.lat; });
            for (var k = 0; k < order.length; k++) {
                var q = order[k], hot = lit(q);
                pin(q.lat, q.lon, q.label, hot ? Theme.accent : Theme.withAlpha(Theme.foreground, picked ? Style.textFaint : 1), Style.spaceReal(2.5));
            }
        }
    }
}
