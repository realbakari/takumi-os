// Run by test/hands-line. Loads shell/Hands/Line.js as the shell does (its .pragma line is QML's, so it is dropped here)
// and checks where the one line Hands draws runs, how far it has come, and which of your words it is under.
"use strict";
const fs = require("fs"), path = require("path"), vm = require("vm");
const src = fs.readFileSync(path.join(__dirname, "..", "shell/Hands/Line.js"), "utf8").replace(/^\.pragma .*$/m, "");
const box = { module: { exports: {} } };
vm.runInNewContext(src, box, { filename: "Line.js" });
const L = box.module.exports;

let n = 0, failed = 0;
function check(what, ok, more) { n++; if (!ok) { failed++; console.log("   FAIL: " + what + (more === undefined ? "" : " " + JSON.stringify(more))); } }
const like = (a, b, d) => Math.abs(a - b) <= d;

// --- Where it lies
{
  const own = { x: 832, y: 67, w: 70, h: 32, own: true }, row = { x: 435, y: 265, w: 266, h: 38 };
  check("just clear of a button", L.under(own) === 103 && L.rule(own).x0 === 832 && L.rule(own).x1 === 902);
  check("just under a row's letters", L.under(row) === 297);
  check("clear of a bare point", L.under({ x: 86, y: 86, w: 28, h: 28, point: true }) === 114);
  const small = L.rule({ x: 100, y: 100, w: 8, h: 10, own: true });
  check("never too short to see, the thing in its middle", small.x1 - small.x0 === 28 && small.x0 + small.x1 === 208, small);
  const after = L.rule(row, { side: "after", x: 708, w: 90 }), before = L.rule(own, { side: "before", x: 825, w: 200 });
  check("on under the words that finish its name", after.x1 === 798 && after.own1 === 701 && after.side === "right", after);
  check("on either side", before.x0 === 625 && before.own0 === 832 && before.side === "left", before);
  check("it comes in on the side of those words, else on either", L.doors(after)[0].x === after.x1 && L.doors(before)[0].x === before.x0 && L.doors(L.rule(row)).length === 2);
  for (const [r, way] of [[after, -1], [before, 1], [L.rule(row), 1], [L.rule(row), -1]]) {
    const [mine, yours] = L.shares(r, way), dir = Math.sign(mine[1] - mine[0]);
    check("Takumi's part, a gap, then yours, all one way", dir === Math.sign(yours[1] - yours[0]) && like(Math.abs(yours[0] - mine[1]), 6, 0.01), [mine, yours]);
    check("the two reach from end to end", like(Math.abs(yours[1] - mine[0]), r.x1 - r.x0, 0.01));
  }
  check("the thing itself is yours to press", L.shares(after, -1)[1][0] === after.own1 && L.shares(before, 1)[1][0] === before.own0);
}

// --- The way there
{
  const cols = 40, rows = 24, W = 1366, H = 768, bits = [];
  // Words down the left half; the right half is plain.
  for (let r = 0; r < rows; r++) for (let c = 0; c < cols; c++) bits.push(c > 12 && c < 22 && r > 4 && r < 18 ? 1 : 0);
  let hex = "";
  for (let i = 0; i < bits.length; i += 4) hex += (bits[i] << 3 | bits[i + 1] << 2 | bits[i + 2] << 1 | bits[i + 3]).toString(16);
  const map = { cols, rows, bits: hex };
  check("the map is read as it was written", L.busy(map, 500, 300, W, H) && !L.busy(map, 1000, 300, W, H) && !L.busy(map, -5, 300, W, H) && !L.busy(null, 1, 1, W, H));
  const doors = L.doors(L.rule({ x: 435, y: 265, w: 266, h: 38 })), starts = [{ x: 672, y: 744, way: 1 }, { x: 524, y: 744, way: -1 }];
  const w = L.way(starts, doors, map, W, H), over = v => L.walk(v.curve).filter(p => L.busy(map, p.x, p.y, W, H)).length;
  check("it ends where it comes in", w.curve[3].x === w.end.x && w.curve[3].y === w.end.y && doors.includes(w.end));
  check("level at both ends", w.curve[0].y === w.curve[1].y && w.curve[2].y === w.curve[3].y);
  check("over less than the other ways would be", starts.every(s => doors.every(d => over(w) <= over(L.way([s], [d], null, W, H)) + 1)), over(w));
  check("its length is what it is", like(w.length, L.lengthOf(L.walk(w.curve, 400)), 1));
  const box = { x: 760, y: 420, w: 200, h: 120 }, round = L.way(starts, doors, map, W, H, [box]);
  check("round the words that are drawn", !L.walk(round.curve).some(p => p.x > box.x && p.x < box.x + box.w && p.y > box.y && p.y < box.y + box.h));
}

// --- How far it has come
{
  const ms = 1000, way = 520, long = 260;
  let last = { way: 0, fill: 0 }, on = true;
  for (let t = 0; t <= ms; t += 4) { const h = L.head(t, ms, way, long); if (h.way < last.way || h.fill < last.fill) on = false; last = h; }
  check("only ever forward", on);
  check("full when the time is up, and not a moment before", last.fill === 1 && L.head(ms + 50, ms, way, long).fill === 1 && L.head(ms - 1, ms, way, long).fill < 1);
  const tw = L.travel(way, ms), end = (L.head(tw, ms, way, long).way - L.head(tw - 1, ms, way, long).way) * way, pace = long / (ms - tw);
  check("it slows to the pace of the filling", like(end, pace, pace * 0.12), [end, pace]);
  check("the most of the time is the filling", tw <= 0.4 * ms && L.travel(5000, 300) <= 120 && L.travel(0, 300) === 0);
  check("half way in time is half full", like(L.head(tw + (ms - tw) / 2, ms, way, long).fill, 0.5, 0.001));
  check("what is behind it is gone soon after it is there", L.head(tw + 240, ms, way, long).from === 1);
}

// --- Its colour
{
  const accents = [[0.247, 0.714, 0.878], [0.835, 0.451, 0.173], [1, 0.82, 0.4], [0.36, 0.42, 0.48]];
  const grounds = [[1, 1, 1], [0, 0, 0], [0.99, 0.99, 0.98], [0.18, 0.18, 0.18], [0.5, 0.5, 0.5], [0.95, 0.6, 0.2], [0.024, 0.035, 0.05]];
  for (const g of grounds) for (const a of accents) for (const r of [3, 4.5])
    check("it reads on what is behind it", L.contrast(L.fit(a, g, r), g) >= r, [a, g, r, L.contrast(L.fit(a, g, r), g)]);
  check("one that reads is left as it is", L.fit(accents[0], grounds[1], 3) === accents[0]);
}

// --- Whose words
{
  const asked = "Send Ana the signed board deck, then tidy my downloads";
  const says = p => p.map(x => [asked.slice(x.from, x.to), x.state]);
  const parts = ["Send Ana the signed board deck", "tidy my downloads"];
  check("your words in its parts", JSON.stringify(says(L.pieces(asked, parts, 0))) === JSON.stringify([[parts[0], "now"], [parts[1], "next"]]));
  check("the first done, the second under way", JSON.stringify(says(L.pieces(asked, parts, 1))) === JSON.stringify([[parts[0], "done"], [parts[1], "now"]]));
  check("all of it done", says(L.pieces(asked, parts, 2)).every(x => x[1] === "done"));
  check("the words an act is about", JSON.stringify(says(L.pieces(asked, parts, 0, "the signed  Board deck."))) === JSON.stringify([["the signed board deck", "now"]]), says(L.pieces(asked, parts, 0, "the signed  Board deck.")));
  check("with what is done before them", JSON.stringify(says(L.pieces(asked, parts, 1, "downloads"))) === JSON.stringify([[parts[0], "done"], ["downloads", "now"]]));
  check("words nobody said change nothing", says(L.pieces(asked, parts, 0, "the invoice")).length === 2);
  check("parts put in other words: all of it is under way", JSON.stringify(says(L.pieces(asked, ["E-mail the deck"], 0))) === JSON.stringify([[asked, "now"]]));
  check("no parts yet: all of it", JSON.stringify(says(L.pieces(asked, [], 0))) === JSON.stringify([[asked, "now"]]));
  check("nothing asked, nothing underlined", L.pieces("", [], 0).length === 0);
  check("signs in the words are only signs", L.within("What is 3 * (4 + 5)? Ask c:\\temp", "3 * (4 + 5)") !== null && L.within("a.b", "a?b") === null);
  check("in any script", L.within("Schick Ana die Präsentation", "die präsentation").from === 11 && L.within("把文件发给安娜", "发给安娜").from === 3);
}

// A sentence longer than its room.
{
  const wide = t => t.length * 7, all = p => p.map(x => x.text).join("");
  const asked = "Go through my downloads from this month, put the invoices into Accounts, then tell Jonas what is missing";
  const parts = ["Go through my downloads from this month", "put the invoices into Accounts", "tell Jonas what is missing"];
  const cut = at => { const o = []; let x = 0; for (const p of L.pieces(asked, parts, at)) { if (p.from > x) o.push({ text: asked.slice(x, p.from), state: "" }); o.push({ text: asked.slice(p.from, p.to), state: p.state }); x = p.to; } if (x < asked.length) o.push({ text: asked.slice(x), state: "" }); return o; };
  check("one that fits is left as it is", L.seen(cut(0), 2000, wide).length === cut(0).length);
  for (const [at, room] of [[0, 420], [1, 420], [2, 420], [0, 300], [1, 300], [2, 300], [0, 120], [1, 120], [2, 120], [3, 420]]) {
    const s = L.seen(cut(at), room, wide), words = all(s);
    check("it keeps to its room (" + at + ", " + room + ")", wide(words) <= room, words);
    check("and holds the words under way", at > 2 || s.some(p => p.state === "now" && parts[at].startsWith(p.text.trim().split(" ")[0])), s);
    check("whole words, with a mark where some are left out", words.replace(/…/g, " ").split(/\s+/).filter(x => x).every(w => asked.split(/[\s,]+/).includes(w.replace(/,$/, ""))) && words.includes("…"), words);
    check("no space or comma before the mark, no two marks together", !/[\s,]…$/.test(words) && !/……|… …/.test(words), words);
  }
  check("read from its start while it can be", all(L.seen(cut(0), 420, wide)).startsWith("Go through"));
  check("from the words under way once it cannot", all(L.seen(cut(1), 300, wide)).startsWith("… put the invoices"), all(L.seen(cut(1), 300, wide)));
  check("the last words end it", all(L.seen(cut(2), 420, wide)).endsWith("what is missing"));
  check("in a script without spaces it is cut between letters", (() => { const w = all(L.seen([{ text: "把下载里的发票按月份放进账目文件夹", state: "now" }], 63, wide)); return w.length === 9 && w.endsWith("…"); })());
  check("one word longer than the room is still said", all(L.seen([{ text: "Donaudampfschifffahrtsgesellschaft", state: "now" }], 50, wide)) === "Donaudampfschifffahrtsgesellschaft");
}

console.log(failed ? failed + " of " + n + " failed" : "   " + n + " checks");
process.exit(failed ? 1 : 0);
