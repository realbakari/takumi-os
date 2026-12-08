// Sketch's ink (shell/apps/Sketch/Ink.js) under node, for test/sketch: rough shapes straightened, scribbles left as
// they are, the eraser's reach, the box round the ink, a calm line from a shaking hand, and the canvas calls a part
// makes. Prints one line per failure and exits 1 if any.
const fs = require("fs");
const path = require("path");
const src = fs.readFileSync(path.join(__dirname, "../shell/apps/Sketch/Ink.js"), "utf8").replace(/^\.pragma.*$/m, "");
const Ink = new Function(src + "; return { recognise, touches, bounds, settle, paint, widthAt, textAt, barbs };")();

let bad = 0, n = 0;
function check(what, ok) { n++; if (!ok) { console.log("   FAIL: " + what); bad = 1; } }
const j = JSON.stringify;

// A shaky line, level within 5°: a line, put exactly level.
const line = [];
for (let i = 0; i <= 20; i++) line.push([10 + i * 10, 50 + (i % 2 ? 2 : -2) + i * 0.3]);
let s = Ink.recognise(line);
check("a shaky line is a line, put level (" + j(s) + ")", s && s.kind === "line" && s.to[1] === 48);

// The same line with a hook back at its end: an arrow to the furthest point.
const arrow = line.concat([[196, 42], [186, 34], [178, 28]]);
s = Ink.recognise(arrow);
check("a line ending in a hook is an arrow (" + j(s) + ")", s && s.kind === "arrow" && Math.round(s.to[0]) === 210);

// A wobbly closed loop: an ellipse; nearly round, a circle.
const loop = [];
for (let i = 0; i <= 40; i++) { const t = i / 40 * 2 * Math.PI; loop.push([100 + 60 * Math.cos(t) + (i % 3), 100 + 30 * Math.sin(t)]); }
s = Ink.recognise(loop);
check("a closed loop is an ellipse (" + j(s) + ")", s && s.kind === "ellipse" && s.to[0] - s.from[0] > s.to[1] - s.from[1]);
const round = loop.map(p => [p[0], 100 + (p[1] - 100) * 2]);
s = Ink.recognise(round);
check("nearly round is a circle (" + j(s) + ")", s && s.kind === "ellipse" && Math.abs((s.to[0] - s.from[0]) - (s.to[1] - s.from[1])) < 0.01);

// A rough rectangle, back to where it began.
const box = [], C = [[0, 0], [120, 0], [120, 60], [0, 60], [0, 3]];
for (let e = 0; e < 4; e++) for (let i = 0; i < 10; i++) {
    const a = C[e], b = C[e + 1];
    box.push([a[0] + (b[0] - a[0]) * i / 10 + (i % 2), a[1] + (b[1] - a[1]) * i / 10]);
}
s = Ink.recognise(box);
check("a rough box is a rectangle (" + j(s) + ")", s && s.kind === "rect" && s.from[0] === 0 && s.to[0] === 121 && s.to[1] === 60);

// A zigzag is none of them, unless the Shapes tool asks for the nearest.
const zig = [[0, 0], [30, 40], [60, 0], [90, 40], [120, 0]];
check("a zigzag stays as drawn", Ink.recognise(zig) === null);
s = Ink.recognise(zig, true);
check("the Shapes tool gives the nearest: a line from start to end (" + j(s) + ")", s && s.kind === "line" && s.to[0] === 120);
check("a dot is nothing", Ink.recognise([[0, 0], [2, 1], [3, 3]], true) === null);

// The eraser: a stroke is touched near its ink, not beside it.
const pen = { kind: "pen", color: "#000000", width: 3, points: line };
check("the eraser touches a stroke under it", Ink.touches(pen, [50, 54], 4));
check("and not one a little way off", !Ink.touches(pen, [50, 80], 4));
check("an arrow by its barbs", Ink.touches({ kind: "arrow", width: 2, from: [0, 0], to: [100, 0] }, Ink.barbs({ width: 2, from: [0, 0], to: [100, 0] })[0], 1));
check("a rectangle by its edge, not its middle", Ink.touches({ kind: "rect", width: 2, from: [0, 0], to: [100, 50] }, [100, 25], 2) && !Ink.touches({ kind: "rect", width: 2, from: [0, 0], to: [100, 50] }, [50, 25], 2));
check("an ellipse by its edge", Ink.touches({ kind: "ellipse", width: 2, from: [0, 0], to: [100, 50] }, [50, 0], 2) && !Ink.touches({ kind: "ellipse", width: 2, from: [0, 0], to: [100, 50] }, [50, 25], 2));
const words = { kind: "text", color: "#000000", size: 20, at: [10, 10], text: "Hello" };
check("text by its words; found again to edit", Ink.touches(words, [30, 20], 1) && Ink.textAt([pen, words], [30, 20]) === 1 && Ink.textAt([pen], [30, 20]) === -1);

// Pressure: thin when light, thick when pressed; without it, the width.
check("pressure changes the width", Ink.widthAt(pen, [0, 0, 0.1]) < 2 && Ink.widthAt(pen, [0, 0, 1]) > 3.5 && Ink.widthAt(pen, [0, 0]) === 3);

// A shaking hand: points pulled towards the last one, a still pen adds none.
check("a point close to the last is not kept", Ink.settle([0, 0], [0.5, 0.2], 1) === null);
const p = Ink.settle([0, 0, 0.5], [10, 0, 0.9], 1);
check("a new point moves part of the way, its pressure too (" + j(p) + ")", p[0] === 5.5 && p[2] === 0.72);

check("the box round the ink, with its width", j(Ink.bounds([{ kind: "pen", width: 2, points: [[0, 0], [10, 10]] }])) === "[-1,-1,11,11]" && Ink.bounds([]) === null);

// What paint() asks of a canvas: highlighters first, then the rest in order; Qt's ellipse takes its box.
const calls = [];
const ctx = new Proxy({}, { get: (o, k) => k in o ? o[k] : (...a) => calls.push(k + (k === "ellipse" ? " " + a.join(",") : "")), set: (o, k, v) => { if (k === "globalAlpha" && v !== 1) calls.push("alpha " + v); o[k] = v; return true; } });
Ink.paint(ctx, [pen, { kind: "highlighter", color: "#ffd166", width: 16, points: [[0, 0], [5, 5], [9, 9]] }, { kind: "ellipse", color: "#000000", width: 2, from: [40, 10], to: [10, 30] }, words]);
const seq = calls.filter(c => /^(alpha|ellipse|fillText|quadraticCurveTo)/.test(c));
check("highlighter first and see-through, then the pen, the ellipse by its box, the words (" + seq.slice(0, 3).join("|") + ")", seq[0] === "alpha 0.32" && seq[1] === "quadraticCurveTo" && seq.includes("ellipse 10,10,30,20") && seq[seq.length - 1] === "fillText");

console.log("   " + n + " ink checks under node");
process.exit(bad);
