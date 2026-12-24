// Sketch's ink (shell/apps/Sketch/Ink.js) under node, for test/sketch: rough shapes straightened, scribbles left as
// they are, the eraser's reach, the box round the ink, a calm line from a shaking hand, and the canvas calls a part
// makes. Prints one line per failure and exits 1 if any.
const fs = require("fs");
const path = require("path");
const src = fs.readFileSync(path.join(__dirname, "../shell/apps/Sketch/Ink.js"), "utf8").replace(/^\.pragma.*$/m, "");
const Ink = new Function(src + "; return { recognise, touches, bounds, settle, paint, widthAt, textAt, barbs, box, boxOf, partAt, within, moved, scaled, recoloured, restyled, scaleFor, layers, widths, papers, rewritten, without, pulled, fileUrl };")();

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

const paragraph = { ...words, text: "A\n\nHello" };
const lines = [];
ctx.fillText = (...args) => lines.push(args);
Ink.paint(ctx, [paragraph]);
check("blank lines keep their space on the canvas", j(lines) === j([["A",10,10],["",10,35],["Hello",10,60]]));
check("the widest line and full height determine fit and selection", j(Ink.bounds([paragraph])) === "[10,10,66,85]" && j(Ink.box(paragraph)) === "[10,10,66,85]");
check("the final line can be reopened and edited as one part", Ink.textAt([paragraph], [50,75]) === 0 && Ink.textAt([paragraph], [50,90]) === -1 && Ink.rewritten([paragraph], paragraph, "A\nB")[0].text === "A\nB");

// Pictures: under everything, drawn once loaded, touched anywhere on them, in the box round the ink.
const pic = { kind: "image", src: "a pictures/1.png", at: [10, 20], size: [100, 50] };
const calls2 = [];
const ctx2 = new Proxy({}, { get: (o, k) => k in o ? o[k] : (...a) => calls2.push(k + (k === "drawImage" ? " " + a.join(",") : "")), set: (o, k, v) => { o[k] = v; return true; } });
Ink.paint(ctx2, [pen, pic], it => "file:///x/" + it.src);
const first = calls2.findIndex(c => c.startsWith("drawImage"));
check("a picture is drawn first, at its place and size (" + calls2[first] + ")", first >= 0 && calls2[first] === "drawImage file:///x/a pictures/1.png,10,20,100,50" && calls2.slice(first + 1).some(c => c === "stroke"));
calls2.length = 0; Ink.paint(ctx2, [pic], () => "");
check("a picture not yet loaded is not drawn", !calls2.some(c => c.startsWith("drawImage")));
check("the eraser touches a picture anywhere on it", Ink.touches(pic, [60, 45], 1) && !Ink.touches(pic, [60, 90], 1));
check("the box round the ink takes in pictures", j(Ink.bounds([pic])) === "[10,20,110,70]");
check("the layers: pictures, highlighters, then ink", j(Ink.layers([pen, { kind: "highlighter", points: [[0, 0]] }, pic])) === "[2,1,0]");

// Choosing: a part's box, a press on it, a box drawn round parts.
const rect = { kind: "rect", color: "#000000", width: 2, from: [200, 200], to: [300, 260] };
check("a part's box takes its width in (" + j(Ink.box(rect)) + ")", j(Ink.box(rect)) === "[199,199,301,261]");
check("the box round two parts", j(Ink.boxOf([rect, pic], [0, 1])) === "[10,20,301,261]");
const parts = [pic, rect, words];
check("a press on a line takes it; inside a box, the box; on a picture, the picture; on nothing, nothing",
      Ink.partAt(parts, [300, 230], 3) === 1 && Ink.partAt(parts, [250, 230], 3) === 1 && Ink.partAt(parts, [50, 40], 3) === 0 && Ink.partAt(parts, [500, 500], 3) === -1);
check("ink over a picture is taken before the picture", Ink.partAt([pic, words], [30, 25], 2) === 1);
check("a box drawn round parts chooses those wholly inside, its corners in any order", j(Ink.within(parts, [320, 280, 0, 0])) === "[0,1,2]" && j(Ink.within(parts, [0, 0, 120, 80])) === "[0,2]" && j(Ink.within(parts, [0, 0, 60, 40])) === "[]");

// Moving, growing, recolouring, a width of their own.
const m = Ink.moved(pen, 10, -5);
check("moved: every point, pressure kept", m.points[0][0] === 20 && m.points[0][1] === pen.points[0][1] - 5 && m !== pen && pen.points[0][0] === 10);
check("moved: a picture, words and a shape by their places", j(Ink.moved(pic, 5, 5).at) === "[15,25]" && j(Ink.moved(rect, 1, 2).to) === "[301,262]" && j(Ink.moved(words, 1, 1).at) === "[11,11]");
const g = Ink.scaled(rect, [200, 200], 2);
check("scaled: a shape grows from the corner held, its line the same width", j(g.from) === "[200,200]" && j(g.to) === "[400,320]" && g.width === 2);
check("scaled: words grow their size, a picture its box", Ink.scaled(words, [0, 0], 1.5).size === 30 && j(Ink.scaled(pic, [10, 20], 0.5).size) === "[50,25]");
const s1 = Ink.scaleFor([0, 0, 100, 50], 2, [200, 100]);
check("a bottom right corner dragged twice as far: twice the size, from the top left", Math.abs(s1.k - 2) < 1e-9 && j(s1.o) === "[0,0]");
check("never smaller than a few units", Ink.scaleFor([0, 0, 100, 50], 2, [-50, -50]).k > 0);
check("recoloured: ink takes the colour; a highlighter in black takes the marker; a picture keeps its own",
      Ink.recoloured(pen, "#123456").color === "#123456" && Ink.recoloured({ kind: "highlighter", color: "#ffd166" }, "#14161b", "#ffcc00").color === "#ffcc00" && Ink.recoloured(pic, "#123456") === pic);
check("restyled: a width for each tool, a size for words, nothing for a picture",
      Ink.restyled(pen, 2).width === Ink.widths.pen[2] && Ink.restyled(rect, 0).width === Ink.widths.shapes[0] && Ink.restyled(words, 2).size === Ink.widths.text[2] && Ink.restyled(pic, 0) === pic);
check("three widths, fine to bold, for every tool", ["pen", "highlighter", "shapes", "text"].every(t => Ink.widths[t].length === 3 && Ink.widths[t][0] < Ink.widths[t][1] && Ink.widths[t][1] < Ink.widths[t][2]));
check("four papers, dots among them", j(Ink.papers) === '["plain","dots","squares","lines"]');

// Parts found by themselves, not where they were: the sketch may change while words are written, a part is dragged
// or the eraser is down.
const hi = { kind: "text", color: "#000000", size: 20, at: [0, 0], text: "Hi" };
let r = Ink.rewritten([pen, hi], hi, "Hello");
check("words written again land on their part", r.length === 2 && r[0] === pen && r[1].text === "Hello" && hi.text === "Hi");
r = Ink.rewritten([hi], hi, "Hello");
check("found again after the parts before them are gone", r.length === 1 && r[0].text === "Hello");
const other = [pen, rect];
check("words from a sketch no longer open touch nothing in this one", Ink.rewritten(other, hi, "Hello") === other && Ink.rewritten(other, hi, "") === other);
check("emptied, the words go; unchanged, nothing changes", j(Ink.rewritten([pen, hi, rect], hi, "").map(it => it.kind)) === '["pen","rect"]' && Ink.rewritten([hi], hi, "Hi").length === 1);
check("the eraser takes the parts it touched, wherever they are now", j(Ink.without([rect, pen, hi], [pen]).map(it => it.kind)) === '["rect","text"]');
const after = [rect];
check("parts undone while the eraser was down take nothing else with them", Ink.without(after, [pen, hi]) === after);
const blue = Ink.recoloured(rect, "#0000ff");
r = Ink.pulled([pen, blue], [1], { dx: 10, dy: 0 });
check("a drag moves the chosen parts as they are when it ends, a new ink kept", r[0] === pen && r[1].color === "#0000ff" && r[1].from[0] === 210);
r = Ink.pulled([rect], [0], { o: [200, 200], k: 2 });
check("a drag by a corner grows them", j(r[0].to) === "[400,320]");
check("pulled with nothing chosen changes nothing", Ink.pulled([pen], [], { dx: 5, dy: 5 })[0] === pen);

// A picture's URL: each part of its path encoded, so # and ? in a folder's name do not end the path.
check("a picture in a folder named with # and ? still loads (" + Ink.fileUrl("/home/a/Sketch #1?/x pictures/1.png") + ")",
      Ink.fileUrl("/home/a/Sketch #1?/x pictures/1.png") === "file:///home/a/Sketch%20%231%3F/x%20pictures/1.png" && Ink.fileUrl("/a/b.png") === "file:///a/b.png");

// Two sheets can start on the same clock tick. A late paste belongs only to the original sheet.
const source = fs.readFileSync(path.join(__dirname, "../shell/apps/Sketch/SketchModel.qml"), "utf8");
const model = { folder: "/pictures", path: "", lastStamp: 0,
    Date: class extends Date { static now() { return 1000; } },
    Qt: { formatDateTime: (d, fmt) => fmt.includes("zzz") ? d.getTime() : 0 } };
const nameSheet = new Function("model", "with (model) {" +
    source.match(/^    function named\(\) \{[\s\S]*?^    \}/m)[0] + "; return named; }")(model);
nameSheet();
const firstSheet = model.path;
model.path = "";
nameSheet();
check("two new sheets in one clock tick have different names", firstSheet !== model.path);
const paste = source.slice(source.indexOf("id: paster"), source.indexOf("    function place("));
const finish = new Function("model", "destination", "paster", "code",
    paste.match(/onExited: .*?=> (\{[\s\S]*?^        \})/m)[1]);
let placements = 0;
model.place = () => placements++;
finish(model, firstSheet, {}, 0);
finish(model, "", {}, 0);
check("paste after switching or closing sheets does not insert anything", placements === 0);
finish(model, model.path, {}, 0);
check("paste on the original sheet still works", placements === 1);
let cached = "", disk = "previous", writeMode = "failed";
const recover = { changed: true, written: false, path: firstSheet, paper: "dots", items: [{}],
    keeper: {stop() {}}, writer: {
        set path(path) { if (!path) cached = ""; },
        setText(data) {
            if (data === cached) return;
            cached = data;
            if (writeMode === "failed") this.failed = true;
            if (writeMode === "ok") disk = data;
        }
    }, reader: {text: () => disk},
    Words: {tr: text => text}, say() {}, leaving() {}, draw() { recover.drawn = true; } };
const actions = ["keep", "finish", "fresh", "open"].map(name =>
    source.match(new RegExp("^    function " + name + "\\([\\s\\S]*?^    }", "m"))[0]).join("\n");
const sketch = new Function("state", "with (state) {" + actions + "; return {keep, finish, fresh, open}; }")(recover);
sketch.fresh(); sketch.open("/other");
check("a failed save blocks close and changing sheets", !sketch.finish() && recover.changed && !recover.written
    && !recover.drawn && recover.path === firstSheet && recover.items.length === 1);
writeMode = "uncommitted";
check("an unreported failed commit cannot release the draft", !sketch.keep() && recover.changed && !recover.drawn);
writeMode = "ok";
check("retry writes and renders the retained sheet", sketch.keep() && !recover.changed && recover.written && recover.drawn);
check("retry does not reuse the failed writer cache", JSON.parse(disk).items.length === 1);
const act = { path: firstSheet, asking: "", said: "", Words: {tr: text => text},
    say(words, bad) { act.said = words; act.bad = bad; }, run(doing, argv, done) { act.done = done; } };
const verbs = new Function("act", "with (act) {" +
    source.slice(source.indexOf("    function last("), source.indexOf("    readonly property string why:")) +
    source.match(/^    function signature\(replace\) \{[\s\S]*?^    }/m)[0] +
    "; return {signature, plain}; }")(act);
verbs.plain(1, [], "Saved");
check("an empty error is not a success", act.bad && act.said !== "Saved");
verbs.plain(3, [], "Saved");
check("a cancelled save is not a success", act.said === "");
verbs.signature(false);
act.path = "/other";
act.done(4, []);
check("a late confirm cannot replace a signature with the next sheet", act.asking === "");

console.log("   " + n + " Sketch checks under node");
process.exit(bad);
