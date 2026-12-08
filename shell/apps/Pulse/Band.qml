// The processor's last two minutes, as ribbons laid one on another: the programs that took the most, each its
// own ribbon and the busiest at the foot, then everything else, up to all that was in use. The height is a
// share of the whole processor, every core together; full height is `ceiling` percent. The chosen program's
// ribbon is drawn in the accent. Every point is a reading (PulseModel.qml); the newest is at the right.
import QtQuick
import "../Look"

Canvas {
    id: band
    property var store: null
    readonly property int beat: store ? store.beat : 0
    readonly property int chosenId: store ? store.chosenId : -1
    readonly property int theme: Theme.revision
    // Where each named ribbon ends at the right edge, for the names beside it: [{ id, middle }], set when painted.
    property var ends: []
    onBeatChanged: requestPaint()
    onChosenIdChanged: requestPaint()
    onThemeChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()

    onPaint: {
        const ctx = getContext("2d");
        ctx.reset();
        const w = width, h = height;
        ctx.lineWidth = Style.hairline;
        // The ground: the foot, the middle and the top of the scale.
        ctx.strokeStyle = Theme.tint(Style.lineHair);
        ctx.beginPath();
        for (const f of [0, 0.5, 1]) { const y = Math.round(h - f * (h - 1)) - 0.5; ctx.moveTo(0, y); ctx.lineTo(w, y); }
        ctx.stroke();
        if (!store || store.past.length === 0) { ends = []; return; }
        const list = store.past, n = Sizes.kept, step = w / (n - 1), from = n - list.length, top = store.ceiling;
        const ids = store.named, found = [];
        const yOf = v => h - Math.min(1, v / top) * (h - 1);
        // Each layer is drawn as the area between its foot and its head, the foot being the layers under it.
        const foot = list.map(() => 0);
        const layer = (get, ink) => {
            const head = list.map((r, i) => foot[i] + get(r));
            ctx.fillStyle = ink;
            ctx.beginPath();
            for (let i = 0; i < list.length; i++) { const x = (from + i) * step; if (i === 0) ctx.moveTo(x, yOf(head[i])); else ctx.lineTo(x, yOf(head[i])); }
            for (let i = list.length - 1; i >= 0; i--) ctx.lineTo((from + i) * step, yOf(foot[i]));
            ctx.closePath();
            ctx.fill();
            const last = list.length - 1, mid = (yOf(foot[last]) + yOf(head[last])) / 2, tall = yOf(foot[last]) - yOf(head[last]);
            for (let i = 0; i < list.length; i++) foot[i] = head[i];
            return { middle: mid, tall: tall };
        };
        ids.forEach((id, k) => {
            const ink = id === chosenId ? Theme.accentTint(0.85) : Theme.withAlpha(Theme.foreground, Sizes.inks[k] ?? Sizes.restInk);
            const end = layer(r => r.by[id] ?? 0, ink);
            found.push({ id: id, middle: end.middle, tall: end.tall, at: k });
        });
        // Everything else that was in use: the processor's whole reading less what is named.
        layer((r, i) => { let s = 0; for (const id of ids) s += r.by[id] ?? 0; return Math.max(0, r.cpu - s); }, Theme.withAlpha(Theme.foreground, Sizes.restInk));
        // The top of it all, as a line: how busy the processor was.
        ctx.strokeStyle = Theme.withAlpha(Theme.foreground, Style.textDim);
        ctx.beginPath();
        for (let i = 0; i < list.length; i++) { const x = (from + i) * step, y = yOf(foot[i]) - 0.5; if (i === 0) ctx.moveTo(x, y); else ctx.lineTo(x, y); }
        ctx.stroke();
        ends = found;
    }
}
