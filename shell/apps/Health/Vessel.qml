// One part of the computer, drawn as itself from what `takumi health --json` says of it and nothing else: the
// processor as its cores with how busy it is risen inside, memory and the disk as bars as full as they are, each
// drive as a block as wide as its size (a circle inside one that spins), the battery as a cell holding its charge
// with a tick at what it holds against new, each sensor as a tube as full as its heat against its limit, each fan
// as a wheel, each security check as a stud on the case's lid, updates as an arrow in with a mark per update that
// waits, backups as an arrow out to another disk. A part that reports nothing is drawn in dashes. Grey is fine;
// the only colour is on a part that waits on you (amber) or failed (red). See docs/health.md.
import QtQuick
import "../Look"

Canvas {
    id: vessel
    property var area: null
    property bool chosen: false
    readonly property string status: area ? area.status : "none"
    readonly property bool troubled: status === "waits" || status === "failed"
    readonly property color tone: status === "failed" ? Theme.danger : Theme.waiting
    readonly property color ink: troubled ? tone : Theme.withAlpha(Theme.foreground, chosen ? Style.textDim : Style.textFaint)
    readonly property color wash: troubled ? Theme.withAlpha(tone, Sizes.fillInk) : Theme.withAlpha(Theme.foreground, chosen ? Sizes.fillInk : Sizes.fillInk * 0.7)
    readonly property color faint: Theme.withAlpha(Theme.foreground, Sizes.dashInk)
    readonly property int theme: Theme.revision
    width: Sizes.vessel   // the row sets it: wider in a wider window, and every bar and block grows with it
    // The arrow of updates runs on past its own row, down to the case's lid in the middle of the next.
    property int tall: Sizes.row          // the row's height: the window says
    readonly property int reach: area && area.id === "updates" ? Math.round(tall / 2) + Style.rowGap : 0
    height: tall + reach

    onAreaChanged: requestPaint()
    onChosenChanged: requestPaint()
    onThemeChanged: requestPaint()
    onWidthChanged: requestPaint()
    onTallChanged: requestPaint()

    // The number a figure carries, by its label: -1 when the area has no such figure.
    function figure(label) {
        const list = area && area.figures ? area.figures : [];
        for (const f of list) if (f.label === label) { const n = parseFloat(f.value); return isNaN(n) ? -1 : n; }
        return -1;
    }

    onPaint: {
        const ctx = getContext("2d");
        ctx.reset();
        if (!area) return;
        const w = width, h = tall, mid = Math.round(h / 2) + 0.5;
        const pad = Sizes.vesselPad, line = Style.hairline;
        ctx.lineWidth = line;
        ctx.lineCap = "round";
        ctx.strokeStyle = ink;
        ctx.fillStyle = wash;

        function dashed(x1, y1, x2, y2) {
            const len = Math.hypot(x2 - x1, y2 - y1), on = Sizes.dash, n = Math.max(1, Math.floor(len / (on * 2)));
            ctx.beginPath();
            for (let i = 0; i < n; i++) {
                const a = (i * 2 * on) / len, b = Math.min(1, (i * 2 * on + on) / len);
                ctx.moveTo(x1 + (x2 - x1) * a, y1 + (y2 - y1) * a);
                ctx.lineTo(x1 + (x2 - x1) * b, y1 + (y2 - y1) * b);
            }
            ctx.stroke();
        }
        function box(x, y, bw, bh, dash) {
            x = Math.round(x) + 0.5; y = Math.round(y) + 0.5; bw = Math.round(bw); bh = Math.round(bh);
            if (!dash) { ctx.strokeRect(x, y, bw, bh); return; }
            dashed(x, y, x + bw, y); dashed(x + bw, y, x + bw, y + bh); dashed(x + bw, y + bh, x, y + bh); dashed(x, y + bh, x, y);
        }
        function ring(x, y, r, dash) {
            ctx.beginPath();
            if (!dash) { ctx.arc(x, y, r, 0, Math.PI * 2); ctx.stroke(); return; }
            for (let i = 0; i < 8; i++) { ctx.moveTo(x + r * Math.cos(i * Math.PI / 4), y + r * Math.sin(i * Math.PI / 4)); ctx.arc(x, y, r, i * Math.PI / 4, i * Math.PI / 4 + Math.PI / 8); }
            ctx.stroke();
        }
        // A bar as full as `share` (0 to 1) from the left.
        function bar(x, y, bw, bh, share) {
            ctx.fillRect(Math.round(x) + 1, Math.round(y) + 1, Math.round((bw - 1) * Math.max(0, Math.min(1, share))), Math.round(bh) - 1);
            box(x, y, bw, bh, false);
        }
        function arrow(x, y1, y2, dash) {
            const head = Sizes.arrowHead;
            if (dash) dashed(x, y1, x, y2); else { ctx.beginPath(); ctx.moveTo(x, y1); ctx.lineTo(x, y2); ctx.stroke(); }
            ctx.beginPath(); ctx.moveTo(x - head, y2 - head); ctx.lineTo(x, y2); ctx.lineTo(x + head, y2 - head); ctx.stroke();
        }

        // The processor's side. What comes in from outside and what goes out line up with its middle.
        const cell = Math.min(h - pad * 2, Sizes.chipMax);
        const id = area.id, none = status === "none";
        if (none) ctx.strokeStyle = faint;

        if (id === "load") {
            // The processor: a cell per core, and how busy it is risen from the bottom.
            const side = cell, x = pad, y = Math.round((h - side) / 2);
            const cores = Math.max(1, Math.round(figure("Cores")));
            const cols = Math.ceil(Math.sqrt(cores)), rows = Math.ceil(cores / cols);
            const busy = Math.max(0, Math.min(100, area.cpu ?? 0)) / 100;
            ctx.fillRect(x + 1, y + 1 + (side - 1) * (1 - busy), side - 1, (side - 1) * busy);
            box(x, y, side, side, false);
            if (cores <= Sizes.coresDrawn) {
                ctx.strokeStyle = Theme.withAlpha(ink, 0.5);
                ctx.beginPath();
                for (let c = 1; c < cols; c++) { const gx = Math.round(x + side * c / cols) + 0.5; ctx.moveTo(gx, y + 1); ctx.lineTo(gx, y + side); }
                for (let r = 1; r < rows; r++) { const gy = Math.round(y + side * r / rows) + 0.5; ctx.moveTo(x + 1, gy); ctx.lineTo(x + side, gy); }
                ctx.stroke();
                ctx.strokeStyle = ink;
            }
            // Memory: as full as it is.
            const mx = x + side + Sizes.vesselGap;
            bar(mx, mid - Sizes.barTall / 2, w - pad - mx, Sizes.barTall, (area.memPercent ?? 0) / 100);
        } else if (id === "storage") {
            bar(pad, mid - Sizes.barTall / 2, w - pad * 2, Sizes.barTall, (area.usedPercent ?? 0) / 100);
        } else if (id === "drives") {
            // Each disk inside, as wide as its size against the others; one that spins has its platter.
            const disks = (area.disks ?? []).slice(0, Sizes.disksDrawn);
            if (!disks.length) { box(pad, mid - Sizes.blockTall / 2, Sizes.blockMin * 2, Sizes.blockTall, true); return; }
            const roots = disks.map(d => Math.sqrt(Math.max(1, d.bytes ?? 0)));
            const sum = roots.reduce((a, b) => a + b, 0), room = w - pad * 2 - Sizes.vesselGap * (disks.length - 1);
            const wide = roots.map(r => Math.max(Sizes.blockMin, room * r / sum * Sizes.blockShare));
            const fit = Math.min(1, room / wide.reduce((a, b) => a + b, 0));   // many disks in a narrow drawing: all of them, thinner
            let x = pad;
            for (let i = 0; i < disks.length; i++) {
                const d = disks[i], bw = wide[i] * fit, y = mid - Sizes.blockTall / 2;
                const verdict = d.said ? d.said.verdict : "";
                const edge = verdict === "failing" ? Theme.danger : verdict === "worn" ? Theme.waiting : d.said ? ink : faint;
                ctx.strokeStyle = edge;
                if (d.said) { ctx.fillStyle = verdict === "failing" || verdict === "worn" ? Theme.withAlpha(edge, Sizes.fillInk) : wash; ctx.fillRect(x + 1, y + 1, bw - 1, Sizes.blockTall - 1); }
                box(x, y, bw, Sizes.blockTall, !d.said);   // never asked: in dashes
                if (d.spinning) ring(x + Math.min(bw, Sizes.blockTall) / 2, mid, Sizes.blockTall / 4, false);
                x += bw + Sizes.vesselGap;
            }
        } else if (id === "battery") {
            const bw = Sizes.cellWide, bh = Sizes.blockTall, x = pad, y = mid - bh / 2;
            if (none) { box(x, y, bw, bh, true); return; }
            const charge = figure("Charge now"), holds = figure("Health");
            if (charge >= 0) ctx.fillRect(x + 1, y + 1, (bw - 1) * Math.min(1, charge / 100), bh - 1);
            box(x, y, bw, bh, false);
            ctx.strokeRect(Math.round(x + bw) + 0.5, Math.round(mid - bh / 4) + 0.5, Sizes.cellNub, Math.round(bh / 2));
            // What it holds full against new: a tick the charge can no longer pass.
            if (holds >= 0 && holds < 100) { const tx = Math.round(x + bw * holds / 100) + 0.5; ctx.beginPath(); ctx.moveTo(tx, y - Sizes.dash); ctx.lineTo(tx, y + bh + Sizes.dash); ctx.stroke(); }
        } else if (id === "heat") {
            const sensors = (area.sensors ?? []).slice(0, Sizes.sensorsDrawn), fans = (area.fans ?? []).slice(0, Sizes.fansDrawn);
            // Every tube and wheel, however narrow the drawing: they give a little together, none is cut off.
            const need = Math.max(1, sensors.length) * (Sizes.tubeWide + Sizes.vesselGap) + Math.max(1, fans.length) * (Sizes.blockTall + Sizes.vesselGap) - Sizes.vesselGap;
            const fit = Math.min(1, (w - pad * 2) / need), gap = Sizes.vesselGap * fit;
            const tall = h - pad * 2, tw = Sizes.tubeWide * fit, r = Sizes.blockTall / 2 * fit;
            let x = pad;
            if (!sensors.length) { box(x, pad, tw, tall, true); x += tw + gap; }
            for (const s of sensors) {
                const top = s.limit > 0 ? s.limit : 100, share = Math.max(0, Math.min(1, s.c / top));
                ctx.strokeStyle = s.hot ? tone : ink;
                ctx.fillStyle = s.hot ? Theme.withAlpha(tone, Sizes.fillInk) : wash;
                ctx.fillRect(x + 1, pad + 1 + (tall - 1) * (1 - share), tw - 1, (tall - 1) * share);
                box(x, pad, tw, tall, false);
                x += tw + gap;
            }
            ctx.strokeStyle = none ? faint : ink;
            x += r;
            if (!fans.length) ring(x, mid, r, true);
            for (const f of fans) {
                ring(x, mid, r, false);
                ctx.beginPath();
                for (let b = 0; b < 3; b++) { const a = b * Math.PI * 2 / 3 - Math.PI / 2; ctx.moveTo(x, mid); ctx.lineTo(x + r * 0.8 * Math.cos(a), mid + r * 0.8 * Math.sin(a)); }
                ctx.stroke();
                x += r * 2 + gap;
            }
        } else if (id === "security") {
            // A stud on the case's lid for each check: full when on, hollow when off, a dash where the computer has none.
            // In a narrow drawing they start right after the arrow that comes in, and stand closer.
            const checks = area.checks ?? [], r = Sizes.stud, end = w - pad - r;
            let x = pad + cell + Sizes.vesselGap + r, pitch = r * 2 + Sizes.vesselGap * 2;
            if (x + pitch * (checks.length - 1) > end) {
                x = pad + cell / 2 + Sizes.arrowHead + Sizes.vesselGap + r;
                pitch = Math.min(pitch, (end - x) / Math.max(1, checks.length - 1));
            }
            for (const c of checks) {
                const waits = c.state === "waits";
                ctx.strokeStyle = waits ? Theme.waiting : ink;
                if (c.state === "none") { ctx.fillStyle = Theme.background; ctx.fillRect(x - r - 1, mid - 2, r * 2 + 2, 4); ctx.beginPath(); ctx.moveTo(x - r / 2, mid); ctx.lineTo(x + r / 2, mid); ctx.stroke(); }
                else {
                    ctx.beginPath(); ctx.arc(x, mid, r, 0, Math.PI * 2);
                    ctx.fillStyle = Theme.background; ctx.fill();
                    if (c.state === "on") { ctx.fillStyle = Theme.withAlpha(Theme.foreground, chosen ? Style.textDim : Style.textFaint); ctx.fill(); }
                    ctx.stroke();
                }
                x += pitch;
            }
        } else if (id === "updates") {
            // In from outside: the arrow, and a mark for each update that waits.
            const x = pad + Math.round(cell / 2) + 0.5;
            arrow(x, pad, height - 2, false);
            const waiting = Math.min(Sizes.waitingDrawn, Math.max(0, Math.round(figure("Waiting"))));
            for (let i = 0; i < waiting; i++) {
                const tx = x + Sizes.vesselGap * 2 + i * (Sizes.dash + 2);
                ctx.beginPath(); ctx.moveTo(tx, mid - Sizes.dash); ctx.lineTo(tx, mid + Sizes.dash); ctx.stroke();
            }
        } else if (id === "backups") {
            // Out to another disk: in dashes until a backup is there to go back to.
            const x = pad + Math.round(cell / 2) + 0.5, kept = status === "ok";
            ctx.strokeStyle = ink;
            arrow(x, 1, mid - 2, !kept);
            box(x - Sizes.blockMin, mid + 2, Sizes.blockMin * 2, h - pad - mid - 2, !kept);
            if (kept) ctx.fillRect(x - Sizes.blockMin + 1, mid + 3, Sizes.blockMin * 2 - 1, h - pad - mid - 3);
        }
    }
}
