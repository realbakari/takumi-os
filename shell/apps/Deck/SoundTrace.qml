// The output as it has sounded for the last twelve seconds: each reading a line as tall as its peak, above and
// below a centre line, the newest at the right. The scale is decibels, so quiet sound still shows; three faint
// lines mark −6, −12 and −24. Silence is the centre line alone. Nothing is drawn that was not read.
import QtQuick
import "../Look"

Canvas {
    id: trace
    property var store: null
    readonly property int beat: store ? store.beat : 0
    readonly property int theme: Theme.revision
    onBeatChanged: requestPaint()
    onThemeChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()

    // A reading from 0 to 1 as a share of half the height, on the decibel scale down to the floor.
    function reach(v) { return v <= 0 ? 0 : Math.max(0, 1 - (20 * Math.log(v) / Math.LN10) / Sizes.floor); }

    onPaint: {
        const ctx = getContext("2d");
        ctx.reset();
        const w = width, h = height, mid = Math.round(h / 2) + 0.5, half = h / 2 - Style.stepTight;
        ctx.lineWidth = Style.hairline;
        // The ground: where −6, −12 and −24 fall, above and below.
        ctx.strokeStyle = Theme.tint(Style.lineHair * 0.7);
        ctx.beginPath();
        for (const m of Sizes.marks) {
            const r = Math.round(half * (1 - m / Sizes.floor));
            ctx.moveTo(0, mid - r); ctx.lineTo(w, mid - r);
            ctx.moveTo(0, mid + r); ctx.lineTo(w, mid + r);
        }
        ctx.stroke();
        ctx.strokeStyle = Theme.tint(Style.lineHair * 2);
        ctx.beginPath(); ctx.moveTo(0, mid); ctx.lineTo(w, mid); ctx.stroke();
        if (!store) return;
        const list = store.peaks, n = Sizes.kept, step = w / n;
        ctx.lineWidth = Math.max(1, Math.floor(step) - 1);
        ctx.lineCap = "round";
        const from = n - list.length;
        // Older readings fainter, the last second at full strength.
        for (let pass = 0; pass < 2; pass++) {
            ctx.strokeStyle = Theme.withAlpha(Theme.foreground, pass === 0 ? Style.textFaint : Style.textDim + 0.2);
            ctx.beginPath();
            for (let i = 0; i < list.length; i++) {
                const fresh = i >= list.length - 20;
                if ((pass === 1) !== fresh) continue;
                const r = reach(list[i]) * half;
                if (r < 0.5) continue;
                const x = Math.round((from + i + 0.5) * step) + 0.5;
                ctx.moveTo(x, mid - r); ctx.lineTo(x, mid + r);
            }
            ctx.stroke();
        }
        // What passes the first line, the top six decibels, is drawn again in the waiting colour: close to clipping.
        const hot = half * (1 - Sizes.marks[0] / Sizes.floor);
        ctx.strokeStyle = Theme.waiting;
        ctx.beginPath();
        for (let i = 0; i < list.length; i++) {
            const r = reach(list[i]) * half;
            if (r <= hot) continue;
            const x = Math.round((from + i + 0.5) * step) + 0.5;
            ctx.moveTo(x, mid - r); ctx.lineTo(x, mid - hot);
            ctx.moveTo(x, mid + hot); ctx.lineTo(x, mid + r);
        }
        ctx.stroke();
    }
}
