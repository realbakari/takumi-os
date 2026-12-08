// The tuner: Radio's dial. Every station listed is a mark on one scale, placed by how far it broadcasts
// from here, from ten kilometres to the far side of the world, ten times as far for each step of the scale.
// A mark's height is how many times the station was played in the last day; a kept station's mark is in
// the accent's tint. The station playing has the needle. Stations placed at the same spot (their country's
// middle) stand side by side, so a crowd reads as a crowd, and fainter: their distance is a guess. Pointing at a mark names it; pressing plays it.
import QtQuick
import "../Look"
import "../Parts"

Item {
    id: tuner
    property var here: null          // { lat, lon }
    property var stations: []        // the stations listed
    property var keptIds: ({})       // id → true
    property string playingId: ""
    signal picked(string id)

    readonly property real far: 20015                   // kilometres: half the way round
    readonly property real pad: Style.stepGroup
    readonly property real foot: Style.micro + Style.stepSnug   // the scale's numbers
    readonly property real ground: height - foot                // the scale's line
    readonly property real tallest: ground - Style.micro - Style.stepSnug * 2
    property int pointed: -1
    readonly property int theme: Theme.revision

    function km(a, b) {
        const r = Math.PI / 180, dLat = (b.lat - a.lat) * r, dLon = (b.lon - a.lon) * r;
        const h = Math.sin(dLat / 2) ** 2 + Math.cos(a.lat * r) * Math.cos(b.lat * r) * Math.sin(dLon / 2) ** 2;
        return 12742 * Math.asin(Math.min(1, Math.sqrt(h)));
    }
    function at(d) { return pad + (Math.log(Math.max(10, Math.min(far, d))) / Math.LN10 - 1) / (Math.log(far) / Math.LN10 - 1) * (width - pad * 2); }
    function thousands(n) { return String(Math.round(n)).replace(/\B(?=(\d{3})+(?!\d))/g, ","); }

    // Each station's place on the scale; those on the same spot fanned out a step apart.
    readonly property var marks: {
        if (!here || width <= 0) return [];
        const out = [], most = Math.max(1, ...stations.map(s => s.listeners || 0)), by = {};
        for (const s of stations) {
            if (s.lat === null || s.lat === undefined) continue;
            const d = km(here, s), x = Math.round(at(d));
            (by[x] = by[x] || []).push({ s: s, d: d, x: x, lift: Math.sqrt((s.listeners || 0) / most) });
        }
        const step = Style.spaceReal(3);
        for (const k in by) {
            const group = by[k];
            group.forEach((m, i) => { m.x = Math.round(m.x + (i - (group.length - 1) / 2) * step); out.push(m); });
        }
        return out;
    }
    readonly property var playingMark: marks.find(m => m.s.id === playingId) ?? null

    onMarksChanged: canvas.requestPaint()
    onPlayingIdChanged: canvas.requestPaint()
    onPointedChanged: canvas.requestPaint()
    onThemeChanged: canvas.requestPaint()
    onKeptIdsChanged: canvas.requestPaint()

    Canvas {
        id: canvas
        anchors.fill: parent
        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            const w = width, g = Math.round(tuner.ground) + 0.5;
            // The scale: a line, a graduation at one, two and five of each power of ten, a number at each ten.
            ctx.lineWidth = 1;
            ctx.strokeStyle = Theme.tint(Style.lineHair * 2.5);
            ctx.beginPath(); ctx.moveTo(tuner.pad, g); ctx.lineTo(w - tuner.pad, g); ctx.stroke();
            ctx.font = "500 " + Style.micro + "px '" + Style.monoFamily + "'";
            ctx.textBaseline = "alphabetic";
            for (let p = 10; p <= 10000; p *= 10) {
                for (const f of [1, 2, 5]) {
                    const d = p * f;
                    if (d > tuner.far) continue;
                    const x = Math.round(tuner.at(d)) + 0.5, ten = f === 1;
                    ctx.strokeStyle = Theme.tint(ten ? Style.lineHair * 4 : Style.lineHair * 2);
                    ctx.beginPath(); ctx.moveTo(x, g); ctx.lineTo(x, g + (ten ? Style.stepSnug : Style.stepTight)); ctx.stroke();
                    if (ten) {
                        ctx.fillStyle = Theme.withAlpha(Theme.foreground, Style.textFaint);
                        const words = d === 10 ? Words.tr("10 km") : tuner.thousands(d);
                        ctx.textAlign = d === 10 ? "left" : "center";
                        ctx.fillText(words, d === 10 ? x - 0.5 : x, tuner.height - 1);
                    }
                }
            }
            // The far end is named when there is room beside the last number.
            const end = Words.tr("the far side");
            if (tuner.at(10000) + ctx.measureText("10,000").width / 2 + Style.stepGroup < w - tuner.pad - ctx.measureText(end).width) {
                ctx.textAlign = "right";
                ctx.fillStyle = Theme.withAlpha(Theme.foreground, Style.textFaint);
                ctx.fillText(end, w - tuner.pad, tuner.height - 1);
            }

            // The stations, quiet ones first, then kept ones, then the one pointed at.
            const marks = tuner.marks, low = Math.round(tuner.tallest * 0.16);
            ctx.lineCap = "round";
            ctx.lineWidth = Math.max(2, Style.spaceReal(3));
            for (let pass = 0; pass < 3; pass++) {
                for (let i = 0; i < marks.length; i++) {
                    const m = marks[i], kept = tuner.keptIds[m.s.id] === true, on = i === tuner.pointed;
                    if (m.s.id === tuner.playingId) continue;
                    if ((pass === 0 && (kept || on)) || (pass === 1 && (!kept || on)) || (pass === 2 && !on)) continue;
                    ctx.strokeStyle = on ? Theme.foreground : kept ? Theme.accentTint(0.8) : Theme.tint(m.s.placed === "country" ? 0.2 : 0.45);
                    const top = g - low - m.lift * (tuner.tallest - low);
                    ctx.beginPath(); ctx.moveTo(m.x + 0.5, g - 2); ctx.lineTo(m.x + 0.5, top); ctx.stroke();
                }
            }
            // The needle, on the station playing: the whole height, and a cap.
            const pm = tuner.playingMark;
            if (pm) {
                const x = pm.x + 0.5;
                ctx.strokeStyle = Theme.accent;
                ctx.lineWidth = Math.max(2, Style.spaceReal(3));
                ctx.beginPath(); ctx.moveTo(x, g + Style.stepSnug); ctx.lineTo(x, Style.micro + Style.stepSnug); ctx.stroke();
                ctx.fillStyle = Theme.accent;
                ctx.beginPath(); ctx.arc(x, Style.micro + Style.stepSnug, Style.spaceReal(3), 0, Math.PI * 2); ctx.fill();
            }
        }
    }

    // What the scale reads, at its top left.
    Label {
        id: key
        text: Words.tr("Stations by distance · taller, played more today")
        font.pixelSize: Style.micro
        dim: Style.textFaint
        x: tuner.pad
    }
    // The name over the needle, or over the mark pointed at.
    Label {
        readonly property var m: tuner.pointed >= 0 && tuner.pointed < tuner.marks.length ? tuner.marks[tuner.pointed] : tuner.playingMark
        visible: m !== null
        y: 0
        x: m ? Math.max(key.x + key.width + Style.stepGroup, Math.min(tuner.width - width, m.x - width / 2)) : 0
        text: m ? m.s.name + "  " + tuner.thousands(m.d) + " km" : ""
        font.pixelSize: Style.micro
        font.weight: Font.Medium
        color: m && m.s.id === tuner.playingId ? Theme.accent : Theme.foreground
    }

    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: tuner.pointed >= 0 ? Qt.PointingHandCursor : Qt.ArrowCursor
        function nearest(px) {
            let best = -1, gap = Style.space(8);
            for (let i = 0; i < tuner.marks.length; i++) {
                const d = Math.abs(tuner.marks[i].x - px);
                if (d < gap) { gap = d; best = i; }
            }
            return best;
        }
        onPositionChanged: mouse => tuner.pointed = nearest(mouse.x)
        onExited: tuner.pointed = -1
        onClicked: mouse => { const i = nearest(mouse.x); if (i >= 0) tuner.picked(tuner.marks[i].s.id); }
    }
}
