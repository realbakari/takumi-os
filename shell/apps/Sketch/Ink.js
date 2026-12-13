.pragma library
// Sketch's ink: what a sketch is made of, how each part is drawn, and the few judgements the canvas makes (a rough
// shape straightened, a stroke under the eraser). Plain functions over plain objects, so the window and test/sketch
// (under node) read the same code. lib/sketch.sh draws the same parts with Pillow for the PNG and the PDF: a change
// to how something looks here changes there too. See docs/sketch.md.
//
// A sketch's parts, in its own units (a pixel at 100%), kept in the .json beside its picture:
//   { kind: "pen",         color, width, points: [[x, y], …] or [[x, y, pressure], …] }
//   { kind: "highlighter", color, width, points: [[x, y], …] }                   drawn under everything else
//   { kind: "line" | "arrow" | "rect" | "ellipse", color, width, from: [x, y], to: [x, y] }
//   { kind: "text", color, size, at: [x, y], text }                                at: the top left of the words
//   { kind: "image", src, at: [x, y], size: [w, h] }      a picture: src is its file, named from the sketch's .json's
//                                                         folder; drawn under all the ink
// The sketch itself: { takumi: "sketch", version: 2, paper: "plain" | "dots" | "squares" | "lines", items }. A
// version 1 sketch has no paper: it is dots.

var papers = ["plain", "dots", "squares", "lines"];
// The three widths of a line, fine, medium and bold, by tool; and the three sizes of words.
var widths = { pen: [1.8, 3, 5.5], highlighter: [9, 16, 26], shapes: [1.5, 2.5, 4.5], text: [14, 20, 30] };

var highlighterAlpha = 0.32;    // a highlighter's ink, over the paper
var barbAngle = 0.5;            // an arrow's head: each side this far off the shaft (radians, about 29°)

function dist(a, b) { return Math.hypot(a[0] - b[0], a[1] - b[1]); }
function mid(a, b) { return [(a[0] + b[0]) / 2, (a[1] + b[1]) / 2]; }

// The width at a point: a pen's pressure thins and thickens it; without pressure (a mouse, a finger) it is the width.
function widthAt(item, pt) {
    if (pt.length < 3) return item.width;
    return item.width * (0.35 + 0.95 * Math.max(0, Math.min(1, pt[2])));
}

// A raw point pulled a little towards the last kept one, so a shaking hand draws a calm line. Returns null when it
// is too close to the last to keep (a still pen leaves no pile of points).
function settle(last, raw, minStep) {
    if (!last) return raw;
    const k = 0.55;
    const p = [last[0] + (raw[0] - last[0]) * k, last[1] + (raw[1] - last[1]) * k];
    if (raw.length > 2) p.push(Math.round((last.length > 2 ? last[2] + (raw[2] - last[2]) * k : raw[2]) * 100) / 100);
    if (dist(p, last) < minStep) return null;
    p[0] = Math.round(p[0] * 10) / 10;
    p[1] = Math.round(p[1] * 10) / 10;
    return p;
}

// An arrow's two barbs, back from its point.
function barbs(item) {
    const a = item.from, b = item.to;
    const len = Math.max(10, item.width * 4.5, Math.min(dist(a, b) * 0.25, 22));
    const t = Math.atan2(b[1] - a[1], b[0] - a[0]);
    return [[b[0] - len * Math.cos(t - barbAngle), b[1] - len * Math.sin(t - barbAngle)],
            [b[0] - len * Math.cos(t + barbAngle), b[1] - len * Math.sin(t + barbAngle)]];
}

var family = "Inter";        // the words' face; the window gives its own when Inter is missing
function textFont(item) { return "500 " + Math.round(item.size) + "px \"" + family + "\""; }

// The order parts are drawn in, as indexes: pictures, then highlighters, then the rest of the ink as it was drawn.
function layers(items) {
    const out = [];
    for (let i = 0; i < items.length; i++) if (items[i].kind === "image") out.push(i);
    for (let i = 0; i < items.length; i++) if (items[i].kind === "highlighter") out.push(i);
    for (let i = 0; i < items.length; i++) if (items[i].kind !== "image" && items[i].kind !== "highlighter") out.push(i);
    return out;
}

// paint(ctx, items, picture): the whole sketch, pictures first, then highlighters, so ink stays crisp over them. ctx
// is already placed (its transform maps the sketch's units to the canvas). picture(item) gives what a picture is
// drawn from once it is loaded, or "" until then.
function paint(ctx, items, picture) {
    const order = layers(items);
    for (let i = 0; i < order.length; i++) paintItem(ctx, items[order[i]], picture);
}

function paintItem(ctx, it, picture) {
    ctx.lineCap = "round";
    ctx.lineJoin = "round";
    ctx.globalAlpha = 1;
    ctx.strokeStyle = it.color;
    ctx.fillStyle = it.color;
    switch (it.kind) {
    case "pen": paintPen(ctx, it); break;
    case "highlighter":
        ctx.globalAlpha = highlighterAlpha;
        ctx.lineWidth = it.width;
        tracePath(ctx, it.points);
        ctx.stroke();
        ctx.globalAlpha = 1;
        break;
    case "line": case "arrow":
        ctx.lineWidth = it.width;
        ctx.beginPath();
        ctx.moveTo(it.from[0], it.from[1]);
        ctx.lineTo(it.to[0], it.to[1]);
        if (it.kind === "arrow") {
            const b = barbs(it);
            ctx.moveTo(b[0][0], b[0][1]); ctx.lineTo(it.to[0], it.to[1]); ctx.lineTo(b[1][0], b[1][1]);
        }
        ctx.stroke();
        break;
    case "rect": {
        ctx.lineWidth = it.width;
        const x = Math.min(it.from[0], it.to[0]), y = Math.min(it.from[1], it.to[1]);
        ctx.beginPath();
        ctx.rect(x, y, Math.abs(it.to[0] - it.from[0]), Math.abs(it.to[1] - it.from[1]));
        ctx.stroke();
        break;
    }
    case "ellipse": {
        ctx.lineWidth = it.width;
        const x = Math.min(it.from[0], it.to[0]), y = Math.min(it.from[1], it.to[1]);
        ctx.beginPath();
        ctx.ellipse(x, y, Math.abs(it.to[0] - it.from[0]), Math.abs(it.to[1] - it.from[1]));   // Qt's: the box it fills
        ctx.stroke();
        break;
    }
    case "text":
        ctx.font = textFont(it);
        ctx.textBaseline = "top";
        it.text.split("\n").forEach((line, i) => ctx.fillText(line, it.at[0], it.at[1] + i * lineHeight(it)));
        break;
    case "image": {
        const from = picture ? picture(it) : "";
        if (from) ctx.drawImage(from, it.at[0], it.at[1], it.size[0], it.size[1]);
        break;
    }
    }
}

// The smoothed line through the points: straight to the first midpoint, then a curve through each point to the next
// midpoint, then straight to the end.
function tracePath(ctx, pts) {
    ctx.beginPath();
    if (pts.length === 1) { ctx.moveTo(pts[0][0], pts[0][1]); ctx.lineTo(pts[0][0] + 0.01, pts[0][1]); return; }
    ctx.moveTo(pts[0][0], pts[0][1]);
    for (let i = 1; i < pts.length - 1; i++) {
        const m = mid(pts[i], pts[i + 1]);
        ctx.quadraticCurveTo(pts[i][0], pts[i][1], m[0], m[1]);
    }
    const z = pts[pts.length - 1];
    ctx.lineTo(z[0], z[1]);
}

function paintPen(ctx, it) {
    const pts = it.points;
    if (!pts.length) return;
    if (pts.length === 1 || pts[0].length < 3) {
        if (pts.length === 1) {
            ctx.beginPath();
            ctx.arc(pts[0][0], pts[0][1], widthAt(it, pts[0]) / 2, 0, Math.PI * 2);
            ctx.fill();
            return;
        }
        ctx.lineWidth = it.width;
        tracePath(ctx, pts);
        ctx.stroke();
        return;
    }
    // With pressure each piece has its own width; round ends hide the joins.
    let from = pts[0];
    for (let i = 1; i < pts.length; i++) {
        const last = i === pts.length - 1;
        const to = last ? pts[i] : mid(pts[i], pts[i + 1]);
        ctx.lineWidth = widthAt(it, pts[i]);
        ctx.beginPath();
        ctx.moveTo(from[0], from[1]);
        if (last) ctx.lineTo(to[0], to[1]);
        else ctx.quadraticCurveTo(pts[i][0], pts[i][1], to[0], to[1]);
        ctx.stroke();
        from = to;
    }
}

// --- Straightening a rough shape ---

function pathLength(pts) { let s = 0; for (let i = 1; i < pts.length; i++) s += dist(pts[i - 1], pts[i]); return s; }
// How far a point is from the line through a and b.
function offLine(p, a, b) {
    const l = dist(a, b);
    if (l < 1e-6) return dist(p, a);
    return Math.abs((b[0] - a[0]) * (a[1] - p[1]) - (a[0] - p[0]) * (b[1] - a[1])) / l;
}
function straight(pts, from, to) {
    const a = pts[from], b = pts[to], allowed = Math.max(5, dist(a, b) * 0.08);
    for (let i = from; i <= to; i++) if (offLine(pts[i], a, b) > allowed) return false;
    return true;
}
// A line close to level, upright or diagonal is put exactly there.
function snapAngle(a, b) {
    const t = Math.atan2(b[1] - a[1], b[0] - a[0]), l = dist(a, b);
    const step = Math.PI / 4, near = Math.round(t / step) * step;
    if (Math.abs(t - near) > 0.09) return b;   // about 5°
    return [Math.round((a[0] + l * Math.cos(near)) * 10) / 10, Math.round((a[1] + l * Math.sin(near)) * 10) / 10];
}

// recognise(points, always): the shape a rough stroke meant: a line, an arrow (a line ending in a hook back), a
// rectangle or an ellipse (a closed stroke, whichever its points lie closer to), as { kind, from, to }. null when it
// is none of them, unless `always` (the Shapes tool), when the nearest is given.
function recognise(pts, always) {
    if (pts.length < 2) return null;
    let x0 = Infinity, y0 = Infinity, x1 = -Infinity, y1 = -Infinity;
    for (const p of pts) { x0 = Math.min(x0, p[0]); y0 = Math.min(y0, p[1]); x1 = Math.max(x1, p[0]); y1 = Math.max(y1, p[1]); }
    const w = x1 - x0, h = y1 - y0, diag = Math.hypot(w, h);
    if (diag < 12) return null;
    const a = pts[0], z = pts[pts.length - 1], len = pathLength(pts);

    // An arrow: straight out to the point furthest from the start, then a short hook back.
    let k = 0, far = 0;
    for (let i = 0; i < pts.length; i++) { const d = dist(a, pts[i]); if (d > far) { far = d; k = i; } }
    if (k > 1 && k < pts.length - 1 && straight(pts, 0, k)) {
        const tail = pathLength(pts.slice(k));
        if (tail > far * 0.1 && tail < far * 0.7) return { kind: "arrow", from: a, to: snapAngle(a, pts[k]) };
    }

    if (straight(pts, 0, pts.length - 1)) return { kind: "line", from: a, to: snapAngle(a, z) };

    const closed = dist(a, z) < diag * 0.3 && len > diag * 1.4;
    if (closed && w > 4 && h > 4) {
        const cx = (x0 + x1) / 2, cy = (y0 + y1) / 2, rx = w / 2, ry = h / 2, half = Math.min(w, h) / 2;
        let rectErr = 0, ellErr = 0;
        for (const p of pts) {
            rectErr += Math.min(Math.abs(p[0] - x0), Math.abs(p[0] - x1), Math.abs(p[1] - y0), Math.abs(p[1] - y1)) / half;
            ellErr += Math.abs(Math.hypot((p[0] - cx) / rx, (p[1] - cy) / ry) - 1);
        }
        rectErr /= pts.length; ellErr /= pts.length;
        if (always || Math.min(rectErr, ellErr) < 0.22) {
            // Nearly as tall as wide: a square or a circle.
            const r = v => Math.round(v * 10) / 10;
            let sw = r(w), sh = r(h);
            if (Math.abs(w - h) < Math.max(w, h) * 0.12) sw = sh = r((w + h) / 2);
            return { kind: rectErr < ellErr ? "rect" : "ellipse", from: [r(x0), r(y0)], to: [r(r(x0) + sw), r(r(y0) + sh)] };
        }
    }
    return always ? { kind: "line", from: a, to: snapAngle(a, z) } : null;
}

// --- Under the eraser ---

function nearSegment(p, a, b) {
    const dx = b[0] - a[0], dy = b[1] - a[1], l2 = dx * dx + dy * dy;
    let t = l2 ? ((p[0] - a[0]) * dx + (p[1] - a[1]) * dy) / l2 : 0;
    t = Math.max(0, Math.min(1, t));
    return Math.hypot(p[0] - a[0] - t * dx, p[1] - a[1] - t * dy);
}
function lineHeight(item) { return item.size * 1.25; }
function textBox(item) {
    const lines = item.text.split("\n");
    const longest = lines.reduce((n, line) => Math.max(n, line.length), 0);
    return [item.at[0], item.at[1], item.at[0] + longest * item.size * 0.56, item.at[1] + lineHeight(item) * lines.length];
}

// touches(item, p, r): whether a circle of radius r at p touches the part's ink.
function touches(item, p, r) {
    const reach = r + (item.width || 0) / 2;
    switch (item.kind) {
    case "pen": case "highlighter": {
        const pts = item.points;
        if (pts.length === 1) return dist(p, pts[0]) <= reach;
        for (let i = 1; i < pts.length; i++) if (nearSegment(p, pts[i - 1], pts[i]) <= reach) return true;
        return false;
    }
    case "line": return nearSegment(p, item.from, item.to) <= reach;
    case "arrow": {
        const b = barbs(item);
        return nearSegment(p, item.from, item.to) <= reach || nearSegment(p, b[0], item.to) <= reach || nearSegment(p, b[1], item.to) <= reach;
    }
    case "rect": {
        const x0 = Math.min(item.from[0], item.to[0]), x1 = Math.max(item.from[0], item.to[0]);
        const y0 = Math.min(item.from[1], item.to[1]), y1 = Math.max(item.from[1], item.to[1]);
        return nearSegment(p, [x0, y0], [x1, y0]) <= reach || nearSegment(p, [x1, y0], [x1, y1]) <= reach
            || nearSegment(p, [x1, y1], [x0, y1]) <= reach || nearSegment(p, [x0, y1], [x0, y0]) <= reach;
    }
    case "ellipse": {
        const cx = (item.from[0] + item.to[0]) / 2, cy = (item.from[1] + item.to[1]) / 2;
        const rx = Math.max(1, Math.abs(item.to[0] - item.from[0]) / 2), ry = Math.max(1, Math.abs(item.to[1] - item.from[1]) / 2);
        // Near enough for an eraser: the distance along the ray from the centre.
        const t = Math.atan2((p[1] - cy) / ry, (p[0] - cx) / rx);
        return dist(p, [cx + rx * Math.cos(t), cy + ry * Math.sin(t)]) <= reach;
    }
    case "text": case "image": {
        const b = box(item);
        return p[0] >= b[0] - r && p[0] <= b[2] + r && p[1] >= b[1] - r && p[1] <= b[3] + r;
    }
    }
    return false;
}

// The text part under a point, for editing it again; -1 when none.
function textAt(items, p) {
    for (let i = items.length - 1; i >= 0; i--) if (items[i].kind === "text" && touches(items[i], p, 2)) return i;
    return -1;
}

// rewritten(items, part, text): the sketch with those words written again, found by the part itself, never by where
// it was: the sketch may have changed while they were written. Emptied, the part goes. The same array when the part
// is gone or its words are unchanged.
function rewritten(items, part, text) {
    const i = items.indexOf(part);
    if (i < 0 || part.text === text) return items;
    const n = items.slice();
    if (text === "") n.splice(i, 1); else n[i] = Object.assign({}, part, { text: text });
    return n;
}

// without(items, parts): the sketch without those parts, found by the parts themselves (what the eraser touched);
// the same array when none of them is there any more.
function without(items, parts) {
    const n = items.filter(it => parts.indexOf(it) < 0);
    return n.length === items.length ? items : n;
}

// The box round all the ink, [x0, y0, x1, y1], or null with none.
function bounds(items) {
    let x0 = Infinity, y0 = Infinity, x1 = -Infinity, y1 = -Infinity;
    const take = (x, y, r) => { x0 = Math.min(x0, x - r); y0 = Math.min(y0, y - r); x1 = Math.max(x1, x + r); y1 = Math.max(y1, y + r); };
    for (const it of items) {
        if (it.kind === "image") { take(it.at[0], it.at[1], 0); take(it.at[0] + it.size[0], it.at[1] + it.size[1], 0); }
        else if (it.points) for (const p of it.points) take(p[0], p[1], widthAt(it, p) / 2);
        else if (it.from) { take(it.from[0], it.from[1], it.width); take(it.to[0], it.to[1], it.width * 4); }
        else if (it.at) { const b = textBox(it); take(b[0], b[1], 0); take(b[2], b[3], 0); }
    }
    return x0 === Infinity ? null : [x0, y0, x1, y1];
}

// --- Choosing and moving ---

function r1(v) { return Math.round(v * 10) / 10; }

// box(item): the box round one part, its width taken in, [x0, y0, x1, y1]: what a chosen part is outlined by.
function box(it) {
    if (it.kind === "image") return [it.at[0], it.at[1], it.at[0] + it.size[0], it.at[1] + it.size[1]];
    if (it.kind === "text") return textBox(it);
    let x0 = Infinity, y0 = Infinity, x1 = -Infinity, y1 = -Infinity;
    const take = (p, r) => { x0 = Math.min(x0, p[0] - r); y0 = Math.min(y0, p[1] - r); x1 = Math.max(x1, p[0] + r); y1 = Math.max(y1, p[1] + r); };
    if (it.points) for (const p of it.points) take(p, widthAt(it, p) / 2);
    else {
        take(it.from, it.width / 2); take(it.to, it.width / 2);
        if (it.kind === "arrow") for (const b of barbs(it)) take(b, it.width / 2);
    }
    return [x0, y0, x1, y1];
}
// The box round some parts (by index); null with none.
function boxOf(items, indexes) {
    let b = null;
    for (const i of indexes) {
        if (!items[i]) continue;
        const c = box(items[i]);
        b = b ? [Math.min(b[0], c[0]), Math.min(b[1], c[1]), Math.max(b[2], c[2]), Math.max(b[3], c[3])] : c;
    }
    return b;
}

// partAt(items, p, r): the part a press at p takes hold of, or -1. Ink under the press first, the one on top first;
// then the inside of words, pictures, boxes and ellipses, so a part is easy to take without finding its line.
function partAt(items, p, r) {
    const order = layers(items);
    for (let k = order.length - 1; k >= 0; k--) if (touches(items[order[k]], p, r)) return order[k];
    for (let k = order.length - 1; k >= 0; k--) {
        const it = items[order[k]];
        if (it.kind === "rect") {
            const b = box(it);
            if (p[0] >= b[0] && p[0] <= b[2] && p[1] >= b[1] && p[1] <= b[3]) return order[k];
        } else if (it.kind === "ellipse") {
            const cx = (it.from[0] + it.to[0]) / 2, cy = (it.from[1] + it.to[1]) / 2;
            const rx = Math.max(1, Math.abs(it.to[0] - it.from[0]) / 2), ry = Math.max(1, Math.abs(it.to[1] - it.from[1]) / 2);
            if (Math.hypot((p[0] - cx) / rx, (p[1] - cy) / ry) <= 1) return order[k];
        }
    }
    return -1;
}

// within(items, b): the parts wholly inside the box b ([x0, y0, x1, y1], its corners in any order), as indexes.
function within(items, b) {
    const x0 = Math.min(b[0], b[2]), x1 = Math.max(b[0], b[2]), y0 = Math.min(b[1], b[3]), y1 = Math.max(b[1], b[3]);
    const out = [];
    for (let i = 0; i < items.length; i++) {
        const c = box(items[i]);
        if (c[0] >= x0 && c[2] <= x1 && c[1] >= y0 && c[3] <= y1) out.push(i);
    }
    return out;
}

// pulled(items, chosen, pull): the sketch with the chosen parts (indexes) moved ({ dx, dy }) or grown ({ o, k }), as
// a drag leaves them. Applied to the sketch as it is when the drag ends, so a change made during it stays.
function pulled(items, chosen, pull) {
    const on = {};
    for (const j of chosen) on[j] = true;
    return items.map((it, j) => !on[j] ? it : pull.k !== undefined ? scaled(it, pull.o, pull.k) : moved(it, pull.dx, pull.dy));
}

// The same part, moved by dx, dy.
function moved(it, dx, dy) {
    const at = p => { const q = p.slice(); q[0] = r1(p[0] + dx); q[1] = r1(p[1] + dy); return q; };
    const n = Object.assign({}, it);
    if (it.points) n.points = it.points.map(at);
    if (it.from) { n.from = at(it.from); n.to = at(it.to); }
    if (it.at) n.at = at(it.at);
    return n;
}

// The same part, k times its size, grown from o. Words grow their size and pictures their box; a line keeps its
// width.
function scaled(it, o, k) {
    const at = p => { const q = p.slice(); q[0] = r1(o[0] + (p[0] - o[0]) * k); q[1] = r1(o[1] + (p[1] - o[1]) * k); return q; };
    const n = Object.assign({}, it);
    if (it.points) n.points = it.points.map(at);
    if (it.from) { n.from = at(it.from); n.to = at(it.to); }
    if (it.at) n.at = at(it.at);
    if (it.kind === "text") n.size = Math.max(4, r1(it.size * k));
    if (it.kind === "image") n.size = [Math.max(1, r1(it.size[0] * k)), Math.max(1, r1(it.size[1] * k))];
    return n;
}

// The same part in another ink. A highlighter takes `marker` instead when one is given (black would only grey the
// page); a picture keeps its own colours.
function recoloured(it, color, marker) {
    if (it.kind === "image") return it;
    return Object.assign({}, it, { color: it.kind === "highlighter" && marker ? marker : color });
}

// The same part at the step-th width (0 fine, 1 medium, 2 bold), or words at the step-th size.
function restyled(it, step) {
    switch (it.kind) {
    case "pen": return Object.assign({}, it, { width: widths.pen[step] });
    case "highlighter": return Object.assign({}, it, { width: widths.highlighter[step] });
    case "line": case "arrow": case "rect": case "ellipse": return Object.assign({}, it, { width: widths.shapes[step] });
    case "text": return Object.assign({}, it, { size: widths.text[step] });
    }
    return it;
}

// scaleFor(box, corner, p): with the chosen box's corner (0 top left, 1 top right, 2 bottom right, 3 bottom left)
// dragged to p and the opposite corner staying, how much larger it is and that corner: { k, o }. Never smaller than
// a few units across.
function scaleFor(b, corner, p) {
    const cs = [[b[0], b[1]], [b[2], b[1]], [b[2], b[3]], [b[0], b[3]]];
    const c = cs[corner], o = cs[(corner + 2) % 4];
    const vx = c[0] - o[0], vy = c[1] - o[1], l2 = vx * vx + vy * vy;
    if (l2 < 1e-6) return { k: 1, o: o };
    const least = Math.min(1, 8 / Math.sqrt(l2));
    return { k: Math.max(least, ((p[0] - o[0]) * vx + (p[1] - o[1]) * vy) / l2), o: o };
}

// fileUrl(path): a file's URL with each part of its path encoded, so a folder named with # or ? still loads.
function fileUrl(path) { return "file://" + path.split("/").map(encodeURIComponent).join("/"); }
