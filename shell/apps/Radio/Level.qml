// The sound as it comes out, the last twelve seconds: its envelope, a reading each twentieth of a second,
// mirrored about the middle on the decibel scale down to silence. The last second is in the accent, and a
// hairline marks where the loudest moment reached. It is drawn only while a station plays; otherwise only
// its middle line is.
import QtQuick
import "../Look"

Canvas {
    id: level
    property var store: null
    readonly property int beat: store ? store.beat : 0
    readonly property int theme: Theme.revision
    onBeatChanged: requestPaint()
    onThemeChanged: requestPaint()
    onWidthChanged: requestPaint()

    function reach(v) { return v <= 0 ? 0 : Math.max(0, 1 - (20 * Math.log(v) / Math.LN10) / Sizes.floor); }

    onPaint: {
        const ctx = getContext("2d");
        ctx.reset();
        const w = width, h = height, mid = Math.round(h / 2) + 0.5, half = h / 2 - 1;
        ctx.lineWidth = 1;
        ctx.strokeStyle = Theme.tint(Style.lineHair * 2);
        ctx.beginPath(); ctx.moveTo(0, mid); ctx.lineTo(w, mid); ctx.stroke();
        if (!store || !store.playing || store.peaks.length < 2) return;
        const list = store.peaks, n = Sizes.kept, step = w / (n - 1), from = n - list.length;
        // Smoothed over three readings, so the envelope reads as a shape and not as a comb.
        const r = list.map((v, i) => reach((list[Math.max(0, i - 1)] + v * 2 + list[Math.min(list.length - 1, i + 1)]) / 4) * half);
        function shape(a, b) {
            ctx.beginPath();
            ctx.moveTo((from + a) * step, mid);
            for (let i = a; i <= b; i++) ctx.lineTo((from + i) * step, mid - r[i]);
            for (let i = b; i >= a; i--) ctx.lineTo((from + i) * step, mid + r[i]);
            ctx.closePath();
        }
        const cut = Math.max(0, list.length - 20);
        shape(0, Math.min(list.length - 1, cut + 1));
        ctx.fillStyle = Theme.tint(Style.fillSelected * 2);
        ctx.fill();
        shape(cut, list.length - 1);
        ctx.fillStyle = Theme.accent;
        ctx.fill();
        // The loudest of the twelve seconds.
        const top = Math.max(...r);
        ctx.strokeStyle = Theme.withAlpha(Theme.foreground, Style.textFaint);
        ctx.setLineDash([2, 3]);
        for (const y of [Math.round(mid - top) + 0.5, Math.round(mid + top) - 0.5]) { ctx.beginPath(); ctx.moveTo(0, y); ctx.lineTo(w, y); ctx.stroke(); }
    }
}
