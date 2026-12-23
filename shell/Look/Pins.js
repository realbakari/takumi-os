.pragma library
// A point on a drawing and its name, tied together: the dot, a hairline, the words. Shared by the maps
// (Clock's TerminatorMap, the WorldMap part that Connections and People share) so a name finds its room the same way on all of
// them. A library cannot see Theme or Style, so the caller passes the inks and sizes it wants.
//
// pin(ctx, taken, w, h, cx, cy, name, o) draws one and remembers the room it took in <taken>, a list the
// caller keeps for the whole drawing. o: { ink, ground, tie, dot, gap, tall, lift }.
//   ink     the dot and the words            ground  what is behind, drawn round the dot so lines stop short
//   tie     the hairline's ink, or null for none (the name then sits close)
//   dot     the dot's radius                 gap     from the point to the words
//   tall    a line of words' height          lift    how far a line of words steps when it must move
//   brief   a shorter name for when the whole one has no room anywhere ("Tokyo" for "Tokyo 5:58 am")
// Every point goes to keep() before the first pin(), or a name is written across a dot drawn after it.
// The name is tried beside the point, right then left, then a line higher or lower on either side, then two.
// With no room anywhere the name is left out and the dot stays. Returns true when the name was drawn.
function free(taken, x0, y0, wide, tall, w, h) {
    if (x0 < 2 || x0 + wide > w - 2 || y0 < 0 || y0 + tall > h) return false;
    for (var t = 0; t < taken.length; t++) {
        var o = taken[t];
        if (x0 < o.x + o.w + 6 && o.x < x0 + wide + 6 && y0 < o.y + o.h && o.y < y0 + tall) return false;
    }
    return true;
}
function keep(taken, h, cx, cy, dot) {
    cy = Math.max(4, Math.min(h - 4, cy));
    taken.push({ x: cx - dot - 2, y: cy - dot - 2, w: dot * 2 + 4, h: dot * 2 + 4 });
}
// Reserve the connector as well as the label. A lifted label can otherwise draw a line
// across another city's time, or a later label can land over that same line.
function connector(cx, cy, dot, x, y, width, height) {
    var start = cx + (x > cx ? dot + 2 : -dot - 2);
    var end = x > cx ? x - 4 : x + width + 4;
    var middle = y + height / 2;
    return { x: Math.min(start, end), y: Math.min(cy, middle) - 1,
             w: Math.abs(end - start), h: Math.abs(cy - middle) + 2 };
}
var TRIES = [[1, 0], [-1, 0], [1, -1], [1, 1], [-1, -1], [-1, 1], [1, -2], [1, 2], [-1, -2], [-1, 2]];
function pin(ctx, taken, w, h, cx, cy, name, o) {
    var dot = o.dot, tall = o.tall, gap = o.gap, lift = o.lift || tall + 2;
    cy = Math.max(4, Math.min(h - 4, cy));
    ctx.fillStyle = o.ground;
    ctx.beginPath(); ctx.arc(cx, cy, dot + 1.5, 0, Math.PI * 2); ctx.fill();
    ctx.fillStyle = o.ink;
    ctx.beginPath(); ctx.arc(cx, cy, dot, 0, Math.PI * 2); ctx.fill();
    if (!name) return false;
    var wide = ctx.measureText(name).width, mid = Math.max(tall / 2, Math.min(h - tall / 2, cy)) - tall / 2;
    var tx = -1, ty = mid;
    for (var said = 0; said < (o.brief ? 2 : 1) && tx < 0; said++) {
        if (said === 1) { name = o.brief; wide = ctx.measureText(name).width; }
        for (var a = 0; a < TRIES.length && tx < 0; a++) {
            var x0 = TRIES[a][0] > 0 ? cx + gap : cx - gap - wide, y0 = mid + TRIES[a][1] * lift;
            if (!free(taken, x0, y0, wide, tall, w, h)) continue;
            if (o.tie) {
                var line = connector(cx, cy, dot, x0, y0, wide, tall);
                if (taken.some(r => r.label && line.x < r.x + r.w && r.x < line.x + line.w
                    && line.y < r.y + r.h && r.y < line.y + line.h)) continue;
                taken.push(line);
            }
            tx = x0; ty = y0;
        }
    }
    if (tx < 0) return false;
    taken.push({ x: tx, y: ty, w: wide, h: tall, label: true });
    if (o.tie) {
        ctx.strokeStyle = o.tie; ctx.lineWidth = 1;
        ctx.beginPath();
        ctx.moveTo(cx + (tx > cx ? dot + 2 : -dot - 2), cy);
        ctx.lineTo(tx > cx ? tx - 4 : tx + wide + 4, ty + tall / 2);
        ctx.stroke();
    }
    ctx.fillStyle = o.ink;
    ctx.textBaseline = "middle";
    ctx.fillText(name, tx, ty + tall / 2);
    return true;
}
