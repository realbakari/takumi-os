// One program's share of the processor over the last two minutes, on the band's own scale: the same readings
// as its ribbon, stood on the ground by themselves. Drawn in the accent when the program is the chosen one.
import QtQuick
import "../Look"

Canvas {
    id: trail
    property var store: null
    property int programId: -1
    property bool lit: false
    readonly property int beat: store ? store.beat : 0
    readonly property int theme: Theme.revision
    onBeatChanged: requestPaint()
    onProgramIdChanged: requestPaint()
    onLitChanged: requestPaint()
    onThemeChanged: requestPaint()
    onWidthChanged: requestPaint()

    onPaint: {
        const ctx = getContext("2d");
        ctx.reset();
        const w = width, h = height, foot = h - 0.5;
        ctx.lineWidth = Style.hairline;
        ctx.strokeStyle = Theme.tint(Style.lineHair);
        ctx.beginPath(); ctx.moveTo(0, foot); ctx.lineTo(w, foot); ctx.stroke();
        if (!store || store.past.length < 2) return;
        const list = store.past, n = Sizes.kept, step = w / (n - 1), from = n - list.length, top = store.ceiling;
        const yOf = r => foot - Math.min(1, (r.by[programId] ?? 0) / top) * (h - 1);
        ctx.beginPath();
        list.forEach((r, i) => { const x = (from + i) * step; if (i === 0) ctx.moveTo(x, yOf(r)); else ctx.lineTo(x, yOf(r)); });
        ctx.strokeStyle = lit ? Theme.accent : Theme.withAlpha(Theme.foreground, Style.textDim);
        ctx.stroke();
        ctx.lineTo(w, foot); ctx.lineTo(from * step, foot); ctx.closePath();
        ctx.fillStyle = lit ? Theme.accentTint(Style.fillSelected) : Theme.tint(Style.fillHover);
        ctx.fill();
    }
}
