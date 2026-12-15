// The code a phone's camera reads: the page's address, drawn as Takumi's own. Its modules run together where
// they touch, so the code reads as shapes and not as a grid; its three corners are rounded rings; and in its
// middle stands Takumi's mark, the emblem, on cleared ground. The code is made with the most correction a code
// carries (level H, lib/drop.sh), and the mark covers far less than it can lose, so it still reads.
//
// It is always dark on light, whichever of the theme's two inks is which, with four modules of clear ground
// round it, because that is what cameras read. Round the plate runs the time the page has left, a line that
// shortens as it goes and turns amber in the last minute. Every module is the address; nothing is drawn
// without one. While the firewall keeps phones out (shut) the plate dims and its line is amber all round:
// the code cannot be used until you let phones in, and the page says so over it (DropPage.qml).
import QtQuick
import "../Look"
import "../Parts"

Rectangle {
    id: face
    property var rows: []
    property real share: 1                 // of the time the page stays open, what is left
    property bool late: false              // the last minute
    property bool shut: false              // the firewall keeps phones out: the plate dims, its line is amber
    readonly property bool lightGround: Theme.background.hslLightness > Theme.foreground.hslLightness
    readonly property color ground: lightGround ? Theme.background : Theme.foreground
    readonly property color ink: lightGround ? Theme.foreground : Theme.background
    readonly property int theme: Theme.revision
    readonly property int count: rows.length
    readonly property int cell: count > 0 ? Math.floor(Math.min(width, height) / (count + 2 * Sizes.quietZone)) : 0
    readonly property int x0: Math.round((width - cell * count) / 2)
    readonly property int y0: Math.round((height - cell * count) / 2)
    // The mark's side in modules, odd so it sits on the middle module, and the ground cleared round it.
    readonly property int markModules: { const m = Math.round(count * Sizes.markShare); return m % 2 ? m : m + 1; }
    readonly property int clearFrom: Math.floor((count - markModules) / 2) - 1
    readonly property int clearTo: clearFrom + markModules + 1
    color: shut ? Theme.withAlpha(ground, Sizes.shutPlate) : ground
    radius: Style.tileRadius
    Behavior on color { ColorAnimation { duration: Style.gentle(Style.swap) } }
    onRowsChanged: modules.requestPaint()
    onThemeChanged: { modules.requestPaint(); ring.requestPaint(); }
    onShareChanged: ring.requestPaint()
    onLateChanged: ring.requestPaint()
    onShutChanged: ring.requestPaint()

    function dark(x, y) {
        if (x < 0 || y < 0 || y >= count || x >= count) return false;
        if (x >= clearFrom && x <= clearTo && y >= clearFrom && y <= clearTo) return false;
        return rows[y].charAt(x) === "1";
    }
    function finder(x, y) { return (x < 7 && y < 7) || (x >= count - 7 && y < 7) || (x < 7 && y >= count - 7); }

    Canvas {
        id: modules
        anchors.fill: parent
        opacity: face.shut ? Sizes.shutPlate : 1
        Behavior on opacity { NumberAnimation { duration: Style.gentle(Style.swap) } }
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            const n = face.count, c = face.cell;
            if (n === 0 || c < 1) return;
            const r = c * 0.5, x0 = face.x0, y0 = face.y0;
            ctx.fillStyle = face.ink;
            const round = (x, y, w, h, rr) => {
                ctx.beginPath();
                ctx.moveTo(x + rr, y); ctx.lineTo(x + w - rr, y); ctx.arcTo(x + w, y, x + w, y + rr, rr);
                ctx.lineTo(x + w, y + h - rr); ctx.arcTo(x + w, y + h, x + w - rr, y + h, rr);
                ctx.lineTo(x + rr, y + h); ctx.arcTo(x, y + h, x, y + h - rr, rr);
                ctx.lineTo(x, y + rr); ctx.arcTo(x, y, x + rr, y, rr);
                ctx.closePath();
            };
            // The modules: a round each, and a bridge to each dark neighbour to the right and below.
            for (let y = 0; y < n; y++) for (let x = 0; x < n; x++) {
                if (face.finder(x, y) || !face.dark(x, y)) continue;
                const px = x0 + x * c, py = y0 + y * c;
                ctx.beginPath(); ctx.arc(px + r, py + r, r, 0, 2 * Math.PI); ctx.fill();
                if (face.dark(x + 1, y) && !face.finder(x + 1, y)) ctx.fillRect(px + r, py, c, c);
                if (face.dark(x, y + 1) && !face.finder(x, y + 1)) ctx.fillRect(px, py + r, c, c);
            }
            // The three corners: a rounded ring of seven modules, and a rounded heart of three.
            for (const [fx, fy] of [[0, 0], [n - 7, 0], [0, n - 7]]) {
                const px = x0 + fx * c, py = y0 + fy * c;
                round(px, py, 7 * c, 7 * c, c * 2.2);
                ctx.fill();
                ctx.fillStyle = face.ground;
                round(px + c, py + c, 5 * c, 5 * c, c * 1.5);
                ctx.fill();
                ctx.fillStyle = face.ink;
                round(px + 2 * c, py + 2 * c, 3 * c, 3 * c, c * 1.1);
                ctx.fill();
            }
        }
    }

    // Takumi's mark in the middle, on the ground the modules were cleared from.
    Emblem {
        visible: face.count > 0 && !face.shut
        size: face.cell * face.markModules
        x: face.x0 + face.cell * Math.floor((face.count - face.markModules) / 2)
        y: face.y0 + face.cell * Math.floor((face.count - face.markModules) / 2)
    }

    // The time the page has left, round the plate.
    Canvas {
        id: ring
        anchors.fill: parent
        anchors.margins: -Sizes.ringGap
        onWidthChanged: requestPaint()
        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            if (face.count === 0) return;
            const w = width, h = height, lw = Sizes.ringWide, inset = lw / 2, rr = face.radius + Sizes.ringGap - inset;
            // The plate's edge, as points from the middle of the top round clockwise.
            const pts = [], arc = (cx, cy, a0) => { for (let i = 0; i <= 12; i++) { const a = a0 + i / 12 * Math.PI / 2; pts.push([cx + rr * Math.cos(a), cy + rr * Math.sin(a)]); } };
            pts.push([w / 2, inset]);
            arc(w - inset - rr, inset + rr, -Math.PI / 2);
            arc(w - inset - rr, h - inset - rr, 0);
            arc(inset + rr, h - inset - rr, Math.PI / 2);
            arc(inset + rr, inset + rr, Math.PI);
            pts.push([w / 2, inset]);
            let all = 0;
            for (let i = 1; i < pts.length; i++) all += Math.hypot(pts[i][0] - pts[i - 1][0], pts[i][1] - pts[i - 1][1]);
            ctx.lineWidth = Style.hairline;
            ctx.strokeStyle = Theme.tint(Style.lineHair);
            ctx.beginPath(); pts.forEach((p, i) => i ? ctx.lineTo(p[0], p[1]) : ctx.moveTo(p[0], p[1])); ctx.stroke();
            let want = face.shut ? all : all * Math.max(0, Math.min(1, face.share));
            if (want <= 0) return;
            ctx.lineWidth = lw;
            ctx.lineCap = "round";
            ctx.strokeStyle = face.shut || face.late ? Theme.waiting : Theme.accent;
            ctx.beginPath();
            ctx.moveTo(pts[0][0], pts[0][1]);
            for (let i = 1; i < pts.length && want > 0; i++) {
                const d = Math.hypot(pts[i][0] - pts[i - 1][0], pts[i][1] - pts[i - 1][1]);
                if (d <= want) { ctx.lineTo(pts[i][0], pts[i][1]); want -= d; }
                else { const t = want / d; ctx.lineTo(pts[i - 1][0] + (pts[i][0] - pts[i - 1][0]) * t, pts[i - 1][1] + (pts[i][1] - pts[i - 1][1]) * t); want = 0; }
            }
            ctx.stroke();
        }
    }
}
