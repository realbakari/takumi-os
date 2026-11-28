// Run by test/logic. Loads shell/Look/Rank.js and shell/Look/Arc.js as the shell does (their .pragma line
// is QML's, so it is dropped here) and checks the rules docs/palette.md and Today's arc describe.
"use strict";
const fs = require("fs"), path = require("path"), vm = require("vm");

function load(file) {
  const src = fs.readFileSync(path.join(__dirname, "..", file), "utf8").replace(/^\.pragma .*$/m, "");
  const sandbox = { module: { exports: {} } };
  vm.runInNewContext(src, sandbox, { filename: file });
  return sandbox.module.exports;
}
const Rank = load("shell/Look/Rank.js"), Arc = load("shell/Look/Arc.js");

let n = 0, failed = 0;
function check(what, ok) { n++; if (!ok) { failed++; console.log("   FAIL: " + what); } }
const near = (a, b) => Math.abs(a - b) < 1e-9;
const order = (rows, query, history) => Rank.rank(rows, query, history || {}).map(r => r.id);
const scoreOf = (rows, query, id, history) => Rank.rank(rows, query, history || {}).find(r => r.id === id).score;

// Ranking. Scores are as Providers.qml passes them: the provider's score times its weight.
{
  const files = { id: "app:files", title: "Files", kind: "App", score: 1 };
  const byWord = { id: "app:disks", title: "Disks", keywords: "filesystem partition", kind: "App", score: 1 };
  const byKeyword = { id: "app:nautilus", title: "Nautilus", keywords: "files folders", kind: "App", score: 1 };
  check("a title the query starts beats a keyword the query only starts",
        order([byWord, files], "files")[0] === "app:files");
  check("a title the query starts and a keyword it is whole score the same (0.5 each)",
        near(scoreOf([files], "files", "app:files"), scoreOf([byKeyword], "files", "app:nautilus")));
  check("a title that only holds the query takes 0.3",
        near(scoreOf([{ id: "x", title: "Old profiles", kind: "App", score: 1 }], "files", "x"), 1.3));
  check("case and accents do not matter", near(scoreOf([{ id: "c", title: "Café Wi-Fi", kind: "App", score: 0 }], "CAFE", "c"), 0.5));
  check("every word of a longer query in the title, hyphens ignored, takes 0.4",
        near(scoreOf([{ id: "w", title: "Turn Wi-Fi off", kind: "Setting", score: 0 }], "wifi off", "w"), 0.4));
}
{
  // "power": the Power rows come before an app whose keywords only start with the word.
  const impress = { id: "app:impress", title: "LibreOffice Impress", keywords: "presentation slides powerpoint", kind: "App", score: 1 };
  const balanced = { id: "power:profile:balanced", title: "Balanced", keywords: "power mode profile", kind: "Power", steady: true, score: 0.85 * 0.9 };
  const saver = { id: "power:profile:power-saver", title: "Power saver", keywords: "power mode profile", kind: "Power", steady: true, score: 0.85 * 0.9 };
  const ids = order([impress, balanced, saver], "power");
  check("\"power\" puts the Power rows above an app with \"powerpoint\" (" + ids.join(", ") + ")",
        ids.indexOf("app:impress") > ids.indexOf("power:profile:balanced") && ids.indexOf("app:impress") > ids.indexOf("power:profile:power-saver"));
  check("half a keyword (\"power\" of \"powerpoint\") takes 0.35", near(scoreOf([impress], "power", "app:impress"), 1.35));
  check("the kind's name lifts its rows by 0.35", near(scoreOf([{ id: "p", title: "Balanced", kind: "Power", score: 0 }], "power", "p"), 0.35));
  check("the kind's plural lifts them too", near(scoreOf([{ id: "p", title: "Balanced", kind: "Power", score: 0 }], "powers", "p"), 0.35));
  check("one letter lifts no kind", near(scoreOf([{ id: "p", title: "Balanced", kind: "P", score: 0 }], "p", "p"), 0));
}
{
  const a = { id: "app:a", title: "Alpha", kind: "App", score: 1 }, b = { id: "app:b", title: "Beta", kind: "App", score: 1 };
  check("a row picked before rises above its equal", order([a, b], "", { "app:b": 3 })[0] === "app:b");
  check("each pick adds 0.05", near(scoreOf([b], "", "app:b", { "app:b": 3 }), 1.15));
  check("a steady row keeps its provider's order", near(scoreOf([Object.assign({ steady: true }, b)], "", "app:b", { "app:b": 3 }), 1));
  check("an empty query boosts nothing", near(scoreOf([a], "  ", "app:a"), 1));
  const many = Array.from({ length: 60 }, (_, i) => ({ id: "r" + i, title: "Row " + i, score: i }));
  check("at most 40 rows, best first", Rank.rank(many, "", {}).length === 40 && Rank.rank(many, "", {})[0].id === "r59");
}
{
  // Intent's row is the query itself: no boost, whatever the query matches.
  for (const q of ["power off", "intent", "turn wifi off"]) {
    const intent = { id: "intent:" + q, title: q, subtitle: "Ask Intent", kind: "Intent", score: 0.3 };
    check("Intent's row takes no boost for \"" + q + "\"", near(scoreOf([intent], q, intent.id), 0.3));
  }
  const rows = [{ id: "intent:power off", title: "power off", kind: "Intent", score: 0.3 }, { id: "power:off", title: "Power off", kind: "Power", score: 0.3 }];
  check("an equal row that matches comes before Intent", order(rows, "power off")[0] === "power:off");
}

// The day's arc: dawn at 5:30 (330), night at 20:30 (1230), on a 1440 by 100 arc with 5 to spare.
{
  const up = 330, down = 1230, w = 1440, h = 100, gap = 5, horizon = h * 0.6;
  const at = m => Arc.at(m, up, down, w, h, gap);
  check("dawn's start is on the horizon", near(at(up).y, horizon));
  check("night's start is on the horizon", near(at(down).y, horizon));
  const noon = (up + down) / 2;
  check("halfway from dawn to night is the top, gap below the edge", near(at(noon).y, gap));
  let top = Infinity; for (let m = 0; m < 1440; m++) top = Math.min(top, at(m).y);
  check("nothing on the arc is higher than the top", near(top, at(noon).y));
  check("halfway through the night is the bottom, gap above the edge", near(at((down + (1440 - (down - up)) / 2) % 1440).y, h - gap));
  check("the sun is above the horizon all day", [up + 1, 600, 1000, down - 1].every(m => at(m).y < horizon));
  check("and below it all night", [down + 1, 0, 120, up - 1].every(m => at(m).y > horizon));
  check("the minute sets x", near(at(720).x, w / 2) && near(at(0).x, 0));
  // Other hours (a short winter day) keep the same ends.
  check("a short day still starts and ends on the horizon",
        near(Arc.at(600, 600, 900, w, h, gap).y, horizon) && near(Arc.at(900, 600, 900, w, h, gap).y, horizon));
  check("dawn and night at the same minute do not divide by nothing", Number.isFinite(Arc.at(500, 500, 500, w, h, gap).y));
}

console.log("   " + n + " checks, " + failed + " failed");
process.exit(failed ? 1 : 0);
