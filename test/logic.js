// Run by test/logic. Loads shell/Look/Rank.js, Arc.js, Strip.js and Messages.js as the shell does (their .pragma line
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

{
  const Disk = load("shell/Setup/Disk.js");
  const a = { path: "/dev/sda", ok: true, beside: true, identity: "1" };
  const b = { ...a, path: "/dev/sdb" };
  check("first scan suggests a disk", Disk.afterScan(true, null, "erase", [a]) === a.path);
  check("same disk survives a scan", Disk.afterScan(false, a, "beside", [{...a}]) === a.path);
  for (const disks of [[b], [{...a, identity:"2"}], [{...a, beside:false}], []])
    check("a changed choice clears the target", Disk.afterScan(false, a, "beside", disks) === "");
  check("no automatic reselection", Disk.afterScan(false, null, "erase", [b]) === "");
  check("approval binds the mode", Disk.confirmation(a, "erase") !== Disk.confirmation(a, "beside"));
  check("no approval without a disk", !Disk.confirmation(null, "erase"));
}

check("Settings aliases", ["settings", "Preferences", "Control panel", "options"].every(Rank.settingsQuery));
check("A specific query keeps its other providers", !Rank.settingsQuery("settings reset") && !Rank.settingsQuery("wifi"));

// Ranking. Scores are as Providers.qml passes them: the provider's score times its weight.
{
  const files = { id: "app:files", title: "Files", kind: "App", score: 1 };
  const byWord = { id: "app:disks", title: "Disks", keywords: "filesystem partition", kind: "App", score: 1 };
  const byKeyword = { id: "app:nautilus", title: "Nautilus", keywords: "files folders", kind: "App", score: 1 };
  check("a title the query starts beats a keyword the query only starts",
        order([byWord, files], "files")[0] === "app:files");
  check("a title the query starts (0.5) beats a keyword it is whole (0.35)",
        near(scoreOf([files], "file", "app:files"), 1.5) && near(scoreOf([byKeyword], "files", "app:nautilus"), 1.35));
  check("a title that is the query beats a keyword that is it", order([byKeyword, files], "files")[0] === "app:files" && near(scoreOf([files], "Files", "app:files"), 1.9));
  const talks = ["a", "b", "c", "d", "e"].map(x => ({ id: "app:" + x, title: "App " + x, subtitle: "Opens files", kind: "App", score: 1 }));
  check("once a name answers, three rows that only mention the word are enough", order(talks.concat([files, byKeyword]), "files").join() === "app:files,app:nautilus,app:a,app:b,app:c");
  check("with no name for it, every row that mentions it stays", order(talks, "files").length === 5);
  check("a title that only holds the query takes 0.3",
        near(scoreOf([{ id: "x", title: "Old profiles", kind: "App", score: 1 }], "files", "x"), 1.3));
  check("case and accents do not matter", near(scoreOf([{ id: "c", title: "Café Wi-Fi", kind: "App", score: 0 }], "CAFE", "c"), 0.55));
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
  check("half a keyword (\"power\" of \"powerpoint\") takes 0.225", near(scoreOf([impress], "power", "app:impress"), 1.225));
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
  const shelf = [{ id: "get", kind: "Get", title: "ChatGPT holen", named: "ChatGPT", score: 0.49 }, { id: "codex", kind: "Command", title: "Codex öffnen", keywords: "chatgpt openai", score: 0.72 }];
  check("an app asked for by its whole name comes before one found by a word", order(shelf, "chatgpt")[0] === "get");
  check("and after the one you have", order(shelf.concat([{ id: "app", kind: "App", title: "ChatGPT", score: 1 }]), "chatgpt")[0] === "app");
  check("a part of its name is not its name", near(scoreOf(shelf, "chat", "get"), 0.99));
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

// What stands first never depends on the order rows came in, on an unsteady sort, or on a search word against a title.
{
  const row = (id, title, keywords, score, kind) => ({ id, title, keywords: keywords || "", kind: kind || "Command", score });
  const shuffles = (rows, q) => { const seen = new Set(); for (let i = 0; i < 40; i++) { const r = rows.map(x => [Math.random(), x]).sort((a, b) => a[0] - b[0]).map(x => x[1]); seen.add(order(r, q)[0]); } return [...seen].join(); };
  const lock = [row("lock", "Lock screen", "lock", 0.64), row("face", "Profile picture", "lock login photo", 0.79), row("pin", "Sign-in key", "lock unlock", 0.79)];
  check("\"lock\" is Lock screen, in any order", shuffles(lock, "lock") === "lock");
  const off = [row("off", "Shut down", "turn off power", 0.64), row("touch", "Touchscreen", "turn finger", 0.64)];
  check("\"turn off\" is Shut down", shuffles(off, "turn off") === "off");
  const again = [row("restart", "Restart", "reboot", 0.64), row("updates", "Updates", "restart upgrade", 1, "App")];
  check("a command called what you typed beats an app that answers to it", shuffles(again, "restart") === "restart");
  const equal = Array.from({ length: 30 }, (_, i) => row("e" + i, "Thing " + i, "", 0.5));
  check("equal rows keep the order they came in", order(equal, "thing").join() === equal.map(r => r.id).join());
  // Plain sentences.
  const rows = [row("text", "Text bigger", "font size larger", 0.7), row("clock", "Clock", "alarm timer", 1, "App"), row("bin", "Empty the Trash", "delete rubbish", 0.6)];
  const ask = q => rows.concat([{ id: "intent:" + q, title: q, kind: "Intent", score: 0.3 }]);
  for (const [q, want] of [["make text bigger", "text"], ["set an alarm", "clock"], ["empty the trash", "bin"], ["empty my trash", "bin"]])
    check("\"" + q + "\" finds " + want, order(ask(q), q)[0] === want);
  check("the row that asks is there too, last", order(ask("make text bigger"), "make text bigger").pop() === "intent:make text bigger");
  check("a question is asked first", order(ask("why is my text so small"), "why is my text so small")[0] === "intent:why is my text so small");
  check("unless a row holds every word of it", order(rows.concat([row("whole", "Keep Wi-Fi to 5 GHz", "", 0.5), { id: "intent:x", title: "x", kind: "Intent", score: 0.3 }]), "keep wifi to 5 ghz")[0] === "whole");
  const lists = ["shell/Look/Rank.js", "lib/palette.sh"].map(f => fs.readFileSync(path.join(__dirname, "..", f), "utf8").match(/"(a an the my [a-z ]+)"/)[1]);
  check("the shell and the commands leave out the same small words", lists[0] === lists[1]);
  check("small words alone are no subject", Rank.subject("turn up the") === "" && Rank.subject("wifi") === "");
  check("\"open settings\" is Settings", Rank.settingsQuery("open settings") && Rank.settingsQuery("change my settings"));
  const live = row("w", "Home", "wifi", 0.5); order([live], "home"); live.title = "Office";
  check("a row whose words changed is read again", Rank.held(live, "office") === 2 && Rank.held(live, "home") === 0);
  for (const t of ["Wi-Fi 5GHz LibreOffice a-b", "USB-C 2.4 · x", "HTTPServer iPhone", "-a--B9c"]) {
    const plain = Rank.read(t), slow = Rank.read(t + "é");
    check("the quick reading is the slow one (" + t + ")", slow.text === plain.text + "e" && Object.keys(plain.at).join() === Object.keys(slow.at).filter(i => i < plain.text.length).join());
  }
}

// Near misses: initials and one slip find a title, and rank under every true match.
{
  const code = { id: "app:code", title: "Visual Studio Code", kind: "App", score: 1 };
  const fox = { id: "app:firefox", title: "Firefox", kind: "App", score: 1 };
  const bird = { id: "app:tb", title: "Thunderbird", kind: "App", score: 1 };
  const writer = { id: "app:w", title: "LibreOffice Writer", kind: "App", score: 1 };
  check("\"vsc\" finds Visual Studio Code by its initials", Rank.matches(code, "vsc"));
  check("two letters are not enough for a three-word title", !Rank.matches(code, "vs"));
  check("two letters are the initials of a two-word title", Rank.matches(writer, "lw"));
  check("a letter missing (\"firfox\")", Rank.matches(fox, "firfox"));
  check("a letter extra (\"fireefox\")", Rank.matches(fox, "fireefox"));
  check("two letters swapped (\"thunderbrid\")", Rank.matches(bird, "thunderbrid"));
  check("a slip at the start of a word still being typed (\"thundrb\")", Rank.matches(bird, "thundrb"));
  check("a short query never slips (\"fire\" vs \"fore\")", !Rank.matches({ id: "f", title: "Fore", score: 1 }, "fire"));
  check("the first letter must be right (\"power\" never finds Tower)", !Rank.matches({ id: "t", title: "Tower Defense", score: 1 }, "power"));
  check("two slips are too many (\"frfx\")", !Rank.matches(fox, "frfoks"));
  check("a sentence is not a near miss", !Rank.near("Firefox", "firfox now"));
  check("Intent's row is never a near miss", !Rank.matches({ id: "i", title: "firefox", kind: "Intent" }, "firfox"));
  check("the plain rule still holds: every word somewhere", Rank.matches({ id: "w", title: "Turn Wi-Fi off", kind: "Setting" }, "wifi off"));
  check("a near miss takes 0.2", near(scoreOf([fox], "firfox", "app:firefox"), 1.2));
  const exact = { id: "app:fx", title: "Firefx Tools", kind: "App", score: 1 };
  check("a true match comes before a near miss", order([fox, exact], "firefx").join() === "app:fx,app:firefox");
}

// Where a typed word stands: at the start of a word, or it is only a scrap of one.
{
  const app = (id, title, keywords) => ({ id: id, title: title, keywords: keywords || "", kind: "App", score: 1 });
  const term = app("t", "Terminal"), print = app("p", "Printers"), filter = app("f", "Water filter"), fox = app("x", "Firefox"), office = app("o", "LibreOffice Writer");
  check("\"ter\" finds Terminal and not Printers", order([print, filter, term], "ter").join() === "t");
  check("a scrap of a word answers when nothing better does (\"fox\")", order([print, fox], "fox").includes("x"));
  check("a capital inside a word begins one (\"office\", \"off\")", Rank.held(office, "office") === 2 && Rank.held(office, "off") === 2);
  check("a hyphen joins (\"wifi\") and parts (\"fi\")", Rank.held(app("w", "Turn Wi-Fi off"), "wifi") === 2 && Rank.held(app("w", "Turn Wi-Fi off"), "fi") === 2);
  check("five letters mean themselves inside a longer word (\"schirm\")", Rank.held(app("s", "Sperrbildschirm"), "schirm") === 2 && Rank.held(app("s", "Sperrbildschirm"), "bild") === 1);
  check("a script without spaces is found anywhere", Rank.held(app("j", "\u753b\u9762\u306e\u8a2d\u5b9a"), "\u8a2d\u5b9a") === 2);
  check("accents and capitals are no matter", Rank.held(app("c", "Caf\u00e9 \u00c9toile"), "etoile") === 2);
  const own = { id: "own", title: "Balanced", kind: "Power", score: 0.5 };
  check("a row found for its provider's own reason stays", order([own, term, print], "ter").join() === "t,own");
  check("every word must hold (\"ter off\")", Rank.held(app("a", "Terminal"), "ter off") === 0);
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

// The strip's marks in the Core at rest (shell/Look/Strip.js).
{
  const Strip = load("shell/Look/Strip.js");
  const ws = { id: 1, output: "eDP-1", idx: 1, active_window_id: 12 };
  const win = (id, col, row, o) => Object.assign({ id: id, workspace_id: 1, app_id: "app" + id, title: "T" + id, is_floating: false,
                                                    layout: { pos_in_scrolling_layout: col ? [col, row || 1] : null } }, o || {});
  const ws2 = [win(11, 1), win(12, 2, 1), win(13, 2, 2), win(14, 3), win(15, 0, 0, { is_floating: true }), win(16, 1, 1, { workspace_id: 2 })];
  const m = Strip.marks(ws2, ws);
  const nearTab = Strip.vicinity(m, { windowId: 13 }, 3);
  check("menu tracks its tab independently of focus", nearTab.length === 3 && nearTab[1].target && nearTab[1].id === 13);
  check("menu reaches the floating end in strip order", Strip.vicinity(m, m[3], 2).map(x => x.mark.key).join(" ") === "c3 f15");
  check("no targets for stale, overflow or cramped menus", !Strip.vicinity(m, {windowId: 999}, 5).length &&
        !Strip.vicinity(m, {more: "after", windowId: 12}, 5).length && !Strip.vicinity(m, m[0], 1).length);
  check("a mark per column, left to right, then the floating ones, other workspaces left out",
        m.map(x => x.key).join(" ") === "c1 c2 c3 f15");
  check("a column with two windows is named by the one you are in, and counts both",
        m[1].windowId === 12 && m[1].count === 2 && m[1].focused && m.filter(x => x.focused).length === 1);
  check("a floating window says so", m[3].floating && !m[0].floating);
  const peers = (target, first, last, live = ws2) =>
    Strip.neighbours(target, m, { first, last }, live).map(w => w.id).join(" ");
  check("a stacked menu keeps its other tab", peers(m[1], 0, 4) === "13");
  check("a closed tab is gone immediately", peers(m[1], 0, 4, ws2.filter(w => w.id !== 13)) === "");
  check("left overflow starts with the rest of the nearest column",
        peers({ windowId: 12, more: "before" }, 2, 4) === "13 11");
  check("right overflow includes tabs and floating windows",
        peers({ windowId: 12, more: "after" }, 0, 1) === "13 14 15");
  const gone = Strip.marks(ws2.filter(w => w.id !== 12), ws);
  check("a closed window niri still names as current is neither marked nor named",
        gone.every(x => x.windowId !== 12 && !x.focused) && gone[1].windowId === 13 && gone[1].count === 1);
  const other = Strip.marks(ws2, Object.assign({}, ws, { active_window_id: 13 }));
  check("the other window of the column, when it is the current one", other[1].windowId === 13 && other[1].focused);
  check("no workspace: no marks", Strip.marks(ws2, null).length === 0);
  const many = Array.from({ length: 12 }, (_, i) => ({ focused: i === 9 }));
  const s = Strip.span(many, 7);
  check("more than room: seven, the current among them, as near the middle as the end allows",
        s.last - s.first === 7 && s.first <= 9 && 9 < s.last && s.before === 5 && s.after === 0);
  const s2 = Strip.span(many.map((x, i) => ({ focused: i === 6 })), 7);
  check("in the middle: three each side, counted at each end", s2.first === 3 && s2.before === 3 && s2.after === 2);
  check("room enough: all, nothing counted", JSON.stringify(Strip.span(many.slice(0, 4), 7)) === JSON.stringify({ first: 0, last: 4, before: 0, after: 0 }));
  const spaces = [{ id: 1, idx: 1, output: "eDP-1", active_window_id: 3 }, { id: 2, idx: 2, output: "eDP-1", name: "Work", active_window_id: 4 },
                  { id: 3, idx: 3, output: "eDP-1", active_window_id: null }, { id: 4, idx: 1, output: "DP-1", active_window_id: 9 }];
  // The Horizon (Sky/Horizon.qml): labels over the line and notes under it, whatever the day holds.
  const Line = load("shell/Look/Horizon.js");
  check("two changes in the same second are told apart, and an agent is called by its name", Line.keyOf({ t: 5, ran: "a" }) !== Line.keyOf({ t: 5, ran: "b" }) && Line.who("hands") === "Hands" && Line.who("claude") === "Claude" && Line.who("aider") === "aider");
  check("the hours are every three, on the clock's own, from a late start too",
        Line.hours(21600, 86400, 0).join() === "6,9,12,15,18,21,24" && Line.hours(10800, 86400, 0).join() === "3,6,9,12,15,18,21,24");
  check("a ten minute timer set at 12:15:40 is in 10 min, by the line's own clock, and never in 0",
        Line.minutesTo(735 * 60 + 40 + 600, 735 * 60) === 10 && Line.minutesTo(745 * 60, 735 * 60) === 10 && Line.minutesTo(735 * 60 + 40, 735 * 60) === 1);
  const hit = (a, b) => a.x < b.x + b.w && b.x < a.x + a.w && a.lo < b.hi && b.lo < a.hi;
  let clash = 0, lost = 0, cut = 0, crossed = 0, outside = 0, seed = 7;
  const roll = n => (seed = (seed * 1103515245 + 12345) % 2147483648) % n;
  for (let day = 0; day < 400; day++) {
    const items = []; let x = 60;
    while (x < 1300) { const w = 6 + roll(150), ahead = x > 800; items.push({ x: x, w: w, up: 14 + roll(140), lw: 40 + roll(140), need: ahead }); x += w + roll(ahead ? 200 : 60); }
    const spots = Line.above(items, 38, 8, 1420, 430);
    const labels = items.map((it, i) => spots[i] && { x: spots[i].x, w: it.lw, lo: spots[i].lo, hi: spots[i].lo + 38 });
    labels.forEach((l, i) => { if (!l) { if (items[i].need) lost++; return; }
      if (spots[i].led) labels.forEach((o, j) => { if (o && j !== i && hit(o, { x: items[i].x, w: 1, lo: items[i].up, hi: l.lo })) cut++; });
      if (l.x + l.w > 1420 || l.hi > 430) outside++;
      labels.forEach((o, j) => { if (o && j > i && hit(l, o)) clash++; });
      items.forEach((o, j) => { if (j !== i && hit(l, { x: o.x, w: o.w, lo: 0, hi: o.up })) clash++; }); });
  }
  check("over 400 days no label touches another or a block, or leaves the screen; what is to come always has one (" + [clash, outside, lost, cut].join(" ") + ")", !clash && !outside && !lost && !cut);
  check("side by side, a wide block and its narrow neighbour both keep their words",
        Line.above([{ x: 213, w: 34, up: 36, lw: 52 }, { x: 262, w: 128, up: 134, lw: 123 }, { x: 392, w: 71, up: 74, lw: 85 }], 38, 8, 1420, 430).every(s => s));
  check("a long name does not push its neighbour off its own block",
        Line.above([{ x: 757, w: 54, up: 57, lw: 56, need: true }, { x: 867, w: 72, up: 77, lw: 200, need: true }], 38, 8, 1420, 430).map(s => s.x).join() === "757,867");
  const cross = (items, out) => { let c = 0; items.forEach((a, i) => items.forEach((b, j) => { if (i === j) return;
    const l = out[j].left ? b.x - 8 - b.w : b.x + 8; if (a.x > l && a.x < l + b.w && out[i].down > out[j].down - 36) c++; })); return c; };
  for (let day = 0; day < 200; day++) {
    const items = []; let x = 70 + roll(200); for (let i = 0; i < 1 + day % 4; i++) { items.push({ x: x, w: 120 + roll(120) }); x += 30 + roll(240); }
    const out = Line.below(items, 128, 56, 36, 8, 8, 1432);
    crossed += cross(items, out);
    out.forEach((o, i) => { const l = o.left ? items[i].x - 8 - items[i].w : items[i].x + 8; if (l < 8 || l + items[i].w > 1432) outside++; });
    if (new Set(out.map(o => o.down)).size !== items.length) crossed += 100;
  }
  check("one to four notes hang at depths of their own and no leader runs through another's words (" + [crossed, outside].join(" ") + ")", !crossed && !outside);
  check("nothing hangs when nothing was changed", Line.below([], 1, 1, 1, 1, 0, 9).length === 0);
  const desks = [{ t: 1000, w: 1 }, { t: 2000, w: 2 }];
  check("the desk of a moment is the last noted before it", Line.deskAt(desks, 1500).w === 1 && Line.deskAt(desks, 5000).w === 2 && Line.deskAt(desks, 100) === null);
  check("a moment nobody worked in has none", Line.busyAt([{ t: 1000, end: 1600 }], 1500) && !Line.busyAt([{ t: 1000, end: 1600 }], 1900));
  const small = Line.miniature([{ col: 1, wide: 0.6 }, { col: 2, wide: 0.4 }, { col: 2, wide: 0.4 }], 440, 190, 8);
  check("a small desk keeps its columns' shares and its stacks, inside its box",
        small.length === 3 && small[1].x === small[2].x && small[2].y > small[1].y && Math.abs(small[0].w / small[1].w - 1.5) < 0.01
        && Math.max(...small.map(s => s.x + s.w)) <= 440.01 && Math.max(...small.map(s => s.y + s.h)) <= 190.01);
  const px = (...c) => [].concat(...c), night = [0.04, 0.05, 0.07], snow = [0.9, 0.93, 0.95], white = [1, 1, 1], black = [0, 0, 0];
  const reads = (p, bg, ink, a) => { const d = Line.haze(p, bg, ink, a, 1), u = p.slice(0, 3).map((c, k) => c * (1 - d) + bg[k] * d), w = u.map((c, k) => c * (1 - a) + ink[k] * a);
    return Line.contrast(Line.light(...u), Line.light(...w)); };
  check("no haze over a dark picture with light words, enough of it over a bright one, and one bright spot in ten does not decide, two do",
        Line.haze(px(night, black), night, snow, 0.85, 0.9) === 0 && reads(white, night, snow, 0.85) >= 4.5 && reads(black, snow, night, 0.85) >= 4.5
        && Line.haze(px(...Array(9).fill(night), white), night, snow, 0.85, 0.9) === 0
        && Line.haze(px(...Array(8).fill(night), white, white), night, snow, 0.85, 0.9) === Line.haze(white, night, snow, 0.85, 0.9));
  check("a short block's name stands on its own left edge when it fits beside a taller neighbour", Line.above([{ x: 213, w: 34, up: 36, lw: 47 }, { x: 262, w: 128, up: 134, lw: 119 }], 38, 8, 1420, 430)[0].x === 213);
  const low = [{ x: 867, w: 72, up: 77, lw: 222, need: true }, { x: 879, w: 20, up: 26, lw: 62, need: true }, { x: 891, w: 1, up: 26, lw: 120, need: true }, { x: 1050, w: 147, up: 153, lw: 110, need: true }];
  check("a label with the sky free over it may rise past the ceiling of the others", Line.above(low, 38, 8, 1420, 190)[0] === null && !!Line.above(low.map(i => ({ ...i, ceiling: 340 })), 38, 8, 1420, 190)[0]);
  check("a name never stands over another block than its own", (() => {
    const day = [{ x: 428, w: 24, up: 24, lw: 58 }, { x: 460, w: 16, up: 18, lw: 50 }, { x: 494, w: 43, up: 43, lw: 44 }];
    const at = Line.above(day, 38, 8, 1260, 340);
    return at.every((s, i) => !s || s.x === day[i].x || !day.some((d, k) => k !== i && d.x < s.x + day[i].lw && s.x < d.x + d.w)); })());
  check("a name keeps clear of the painted sun: one ahead rises over it, one behind waits to be pointed at", (() => {
    const sun = [{ x: 860, w: 90, lo: 90, hi: 180 }], ahead = { x: 867, w: 72, up: 77, lw: 200, need: true };
    const [over] = Line.above([ahead], 38, 8, 1420, 430, sun);
    return over.lo >= 180 && over.led && Line.above([{ ...ahead, need: false }], 38, 8, 1420, 430, sun)[0] === null && Line.above([ahead], 38, 8, 1420, 430)[0].lo === 85; })());
  check("with more ahead than there is room for, the soonest keeps its name", (() => {
    const day = [867, 879, 891, 989, 1050].map((x, i) => ({ x: x, w: i === 4 ? 147 : 20, up: i === 4 ? 153 : 26, lw: 120, need: true }));
    const at = Line.above(day, 38, 8, 1420, 330);
    return !!at[0] && at.filter(s => !s).length === 1 && Line.above(day, 38, 8, 1420, 900).every(s => s); })());
  const strip = lit => [].concat(...Array.from({ length: 28 }, (_, j) => [].concat(...Array(4).fill(j >= 13 && j <= 15 ? [lit, lit, lit, 255] : [20, 30, 40, 255]))));
  check("a bright line in a picture is seen, a plain one or a lit bank is not",
        Line.ridged(strip(180), 4, 28) && !Line.ridged(strip(40), 4, 28) && !Line.ridged([].concat(...Array.from({ length: 28 }, (_, j) => [].concat(...Array(4).fill(j > 13 ? [200, 200, 200, 255] : [20, 20, 20, 255])))), 4, 28));
  // The icons on the day's line: each over its own stretch, none touching another, the longest work first.
  let loose = 0, close = 0, off = 0, bare = 0;
  for (let day = 0; day < 300; day++) {
    const done = []; let x = 40;
    while (x < 1240) { const w = 2 + roll(day % 2 ? 160 : 30); done.push({ x: x, w: w, minutes: w }); x += w + roll(40); }
    const at = Line.stand(done, 26, 6, 24, 1342);
    at.forEach((v, i) => { if (v === null) return;
      const a = done[i], mid = v + 13;
      if (a.w >= 26 ? v < a.x - 0.01 || v + 26 > a.x + a.w + 0.01 : v > a.x + 0.01 || v + 26 < a.x + a.w - 0.01) { if (v > 24 && v + 26 < 1342) loose++; }
      if (v < 24 || v + 26 > 1342) off++;
      at.forEach((o, j) => { if (o !== null && j > i && Math.abs(o - v) < 32 - 0.01) close++; }); });
    const longest = done.map((d, i) => i).sort((p, q) => done[q].minutes - done[p].minutes || done[p].x - done[q].x)[0];
    if (at[longest] === null) bare++;
  }
  check("over 300 days each icon stands over its own stretch, on the screen, clear of the others, and the longest work always has one (" + [loose, close, off, bare].join(" ") + ")", !loose && !close && !off && !bare);
  check("two short stretches side by side: the longer keeps its icon", (() => { const at = Line.stand([{ x: 100, w: 8, minutes: 4 }, { x: 110, w: 14, minutes: 7 }], 26, 6, 24, 1342); return at[0] === null && at[1] !== null; })());
  check("nothing was done yet: no icons", Line.stand([], 26, 6, 24, 1342).length === 0);
  check("a window's title loses its app's name and its folder, and nothing else",
        Line.bare("Prices 2027 \u2014 Mozilla Firefox", "Firefox") === "Prices 2027" && Line.bare("Budget.txt (/home/me/Documents) - Text Editor", "Text Editor") === "Budget.txt"
        && Line.bare("Report - final.pdf", "Document Viewer") === "Report - final.pdf" && Line.bare("Notes", "Notes") === "Notes" && Line.bare("Plan (draft)", "Writer") === "Plan (draft)" && Line.bare("", "Files") === "");
  check("a strip wider than the screen is drawn whole", Line.miniature([1, 2, 3, 4].map(c => ({ col: c, wide: 0.5 })), 440, 190, 8).every(s => s.x + s.w <= 440.01));
  const Atlas = load("shell/Look/Atlas.js");
  const local = spaces.slice(0, 3);
  const lanes = Atlas.rows(local, ws2.slice().reverse(), [], null);
  check("map preserves column order, grouped tabs and floating windows",
        lanes[0].tiles.map(t => t.id).join(",") === "11,12,13,14,15" && lanes[0].tiles[2].stacked && lanes[0].tiles[4].floating);
  const mini = lanes[0].layout;
  check("map draws a shared column as a stack, with floats left off the diagram",
        mini.length === 4 && mini[1].x === mini[2].x && mini[2].y === 0.5 && mini[2].h === 0.5);
  check("parked windows are omitted and an empty destination is marked",
        Atlas.rows(local, ws2, [16], null).map(r => r.id).join(",") === "1,3" && lanes[2].fresh);
  check("preview excludes the source and keeps stable IDs when a destination closes",
        Atlas.rows(local.slice(0, 2), ws2, [], {home:1}).map(r => r.id).join(",") === "2");
  {
    const names = { 11: ["Firefox", "Prices 2027"], 12: ["Terminal", "notes: vim"], 13: ["Files", "Café"], 14: ["Terminal", "fire drill"], 15: ["Photos", "A list of files"] };
    const seek = q => Atlas.found(lanes, q, t => names[t.id] ?? ["", ""]);
    check("typing in the map: words start with what is typed, an app's name before a title that holds it",
          seek("fire").count === 2 && seek("fire").best.window === 11 && seek("ire").count === 0 && seek("files").best.window === 13);
    check("typing in the map: every word counts, accents do not", seek("term vim").best.window === 12 && seek("cafe").best.window === 13);
    check("typing in the map: nothing typed or nothing found goes nowhere", seek("").best === null && seek("zebra").rows.length === 0);
  }
  check("the day rail clamps to midnight and now",
        Atlas.minute(-0.1, 800) === 0 && Atlas.minute(0.5, 800) === 720 && Atlas.minute(1, 800) === 800);
  check("Earlier receives unambiguous local time", Atlas.stamp(9) === "00:09" && Atlas.stamp(1381) === "23:01");
  const d = Strip.destinations(spaces, "eDP-1", 1);
  check("where it can go: the other workspaces on its screen, a name by its name, the last empty one is New",
        d.map(x => x.label + "=" + x.ref).join(" ") === "Work=Work New=3");
  check("a workspace holds its windows, floating ones too, and no other's", Strip.held(ws2, 1) === 5 && Strip.held(ws2, 2) === 1 && Strip.held(null, 1) === 0);
  const fill = (t, a) => String(t).replace(/\{(\w+)\}/g, (all, k) => a && a[k] !== undefined ? String(a[k]) : all);
  const English = { tr: fill, n: (c, one, other) => fill(c === 1 ? one : other, { n: c }) };
  check("a workspace's word: its name or number, and what it holds",
        Strip.spaceWords(spaces[1], 3, English) === "Work · 3 windows" && Strip.spaceWords(spaces[0], 1, English) === "Workspace 1 · 1 window"
        && Strip.spaceWords(spaces[2], 0, English) === "Workspace 3 · nothing open" && Strip.spaceWords(null, 2, English) === "");
  const has = id => ["firefox", "foot", "org.gnome.Nautilus", "com.slack.Slack", "gimp", "obsidian", "zed"].includes(id);
  const everyday = ["firefox", "org.gnome.Nautilus", "foot", "org.gnome.TextEditor"];
  check("nothing opened yet: the everyday apps this computer has, in their order",
        Strip.favourites({}, everyday, has, 5).join(" ") === "firefox org.gnome.Nautilus foot");
  check("what you open most leads, then the everyday ones, never twice, at most five, only apps that are here, and not the Palette's other rows",
        Strip.favourites({ "app:gimp": 9, "app:com.slack.Slack": 4, "app:firefox": 4, "app:gone": 20, "theme:ion": 50, "app:zed": 0 }, everyday, has, 5).join(" ")
          === "gimp com.slack.Slack firefox org.gnome.Nautilus foot");
  const now = { foot: "takumi-terminal", footclient: "takumi-terminal" }, ours = id => id === "takumi-terminal" || has(id);
  check("the spare terminal is never offered: what was opened as foot counts for the Terminal, once",
        Strip.favourites({ "app:foot": 9, "app:footclient": 1, "app:takumi-terminal": 2, "app:gimp": 11 }, ["firefox", "takumi-terminal"], ours, 5, now).join(" ") === "takumi-terminal gimp firefox"
          && Strip.favourites({ "app:foot": 9 }, [], has, 5, now).join(" ") === "foot");
  // The Core at rest and its screen.
  const parts = [{ key: "name", want: 100, least: 50 }, { key: "strip", want: 200, least: 100 }, { key: "date", want: 90, least: 90 }, { key: "title", want: 208, least: 56 }];
  const sum = o => Object.values(o).reduce((a, b) => a + b, 0);
  check("room for all: each its own width, and no more than it wants", JSON.stringify(Strip.share(2000, parts)) === JSON.stringify({ name: 100, strip: 200, date: 90, title: 208 }));
  check("less room: the last is cut first", JSON.stringify(Strip.share(500, parts)) === JSON.stringify({ name: 100, strip: 200, date: 90, title: 110 }));
  check("less than that: what is all or nothing goes, never half of it", JSON.stringify(Strip.share(200, parts)) === JSON.stringify({ name: 100, strip: 100, date: 0, title: 0 }));
  check("the parts never pass the room, at any width", Array.from({ length: 700 }, (x, i) => i).every(w => sum(Strip.share(w, parts)) <= w) && sum(Strip.share(-50, parts)) === 0);
  check("a part that wants nothing gets nothing", Strip.share(500, [{ key: "a", want: 0, least: 0 }]).a === 0);
  check("marks: all when they fit, else as many as leave room for the counts, one at least, seven at most",
        Strip.marksIn(200, 5, 34, 64, 7) === 5 && Strip.marksIn(168, 5, 34, 64, 7) === 3 && Strip.marksIn(10, 5, 34, 64, 7) === 1 && Strip.marksIn(1000, 12, 34, 64, 7) === 7);
  check("room for two: two", Strip.favourites({ "app:obsidian": 2 }, everyday, has, 2).join(" ") === "obsidian firefox");
}

// Everything today (shell/Look/Messages.js).
{
  const M = load("shell/Look/Messages.js");
  const now = new Date(2026, 11, 7, 15, 0, 0).getTime(), started = now - 3600 * 1000, midnight = new Date(2026, 11, 7).getTime();
  const recent = [{ key: "n2", app: "Slack", summary: "Ana", at: now - 60000, n: {} }, { key: "n1", app: "Mail", summary: "Invoice", at: now - 120000, n: null }];
  const lines = [{ ts: (midnight - 3600000) / 1000, app: "Slack", summary: "Yesterday" }, { ts: (now - 7200000) / 1000, app: "Slack", summary: "Before" },
                 { ts: (now - 120000) / 1000, app: "Mail", summary: "Invoice" }, "not an object"];
  const all = M.today(recent, lines, started, now, 50);
  check("today: this session's, then what the file holds from before it; yesterday and duplicates left out",
        all.map(e => e.summary).join(",") === "Ana,Invoice,Before");
  check("from the file: no buttons, no code", all[2].n === null && all[2].code === "");
  const full = M.today([{ key: "a", app: "X", summary: "new", at: now - 1000 }, { key: "b", app: "X", summary: "old", at: now - 5000 }],
                       [{ ts: (now - 9000) / 1000, app: "X", summary: "older" }, { ts: (now - 5000) / 1000, app: "X", summary: "old" }], started, now, 2);
  check("a full session list: the file adds what came before its oldest, not what it already holds",
        full.map(e => e.summary).join(",") === "new,old,older");
  const gs = M.groups([{ app: "Mail", at: 5 }, { app: "Slack", at: 9 }, { app: "Mail", at: 7 }, { app: "", at: 1 }]);
  check("grouped by app, the app that spoke last first, each newest first",
        gs.map(g => g.app + ":" + g.items.map(e => e.at).join("/")).join(" ") === "Slack:9 Mail:7/5 An app:1");
  const rs = M.rows(gs);
  check("a heading for each app, then its messages", rs.map(r => r.head ? "#" + r.app : r.at).join(" ") === "#Slack 9 #Mail 7 5 #An app 1");
  check("down and up pass the headings over and stop at the ends",
        M.first(rs) === 1 && M.step(rs, 1, 1) === 3 && M.step(rs, 3, 1) === 4 && M.step(rs, 4, 1) === 6 && M.step(rs, 6, 1) === 6 &&
        M.step(rs, 3, -1) === 1 && M.step(rs, 1, -1) === 1 && M.last(rs) === 6);
  check("nothing today: nothing to choose", M.first([]) === -1 && M.step([], -1, 1) === -1);
  check("a code is offered to copy for its ten minutes, then not",
        M.copyable({ code: "482913", at: now - 60000 }, now, 600000) && !M.copyable({ code: "482913", at: now - 700000 }, now, 600000) && !M.copyable({ code: "", at: now }, now, 600000));
  const kept = M.groups([{ app: "Files", entry: "takumi-files", at: 3, urgent: true }, { app: "Files", at: 2 }]);
  check("a group and its heading know the app they are from, and an urgent message stays one", kept[0].entry === "takumi-files" && M.rows(kept)[0].entry === "takumi-files" && M.rows(kept)[1].urgent === true
        && M.today([], [{ ts: (now - 7200000) / 1000, app: "Battery", summary: "Low", urgency: "critical" }], started, now, 50)[0].urgent === true);
  // Today and the empty Palette have room for a few: never two lines on the same words, however far apart.
  check("a short list has each message once, the newest of it, and no more than it has room for",
        M.different([{ app: "A", summary: "x", at: 9 }, { app: "A", summary: "x", at: 1 }, { app: "B", summary: "x", at: 8 }, { app: "A", summary: "y", at: 7 }, { app: "A", summary: "z", at: 6 }], 3).map(e => e.app + e.at).join() === "A9,B8,A7"
        && M.different(null, 3).length === 0 && M.different([{ app: "A", at: 2 }, { app: "A", at: 1 }], 3).length === 2);
  // The same message said again folds into one, with a count (notifications.md).
  const again = M.groups([{ app: "Backup", summary: "Backup failed", body: "Disk full", at: now - 60000 },
                          { app: "Backup", summary: "Backup failed", body: "Disk full", at: now - 360000 },
                          { app: "Backup", summary: "Backup failed", body: "Disk full", at: now - 660000 },
                          { app: "Backup", summary: "Backup done", body: "", at: now - 700000 },
                          { app: "Backup", summary: "Backup failed", body: "Disk full", at: now - 7200000 }]);
  check("the same words from the same app within ten minutes of each other: one message, three times, since the first",
        again[0].items.length === 3 && again[0].items[0].times === 3 && again[0].items[0].since === now - 660000 && again[0].items[0].at === now - 60000);
  check("other words, or the same words long after, stay messages of their own",
        again[0].items[1].summary === "Backup done" && !again[0].items[1].times && !again[0].items[2].times);
  check("same: other app, other body or too far apart is not the same",
        !M.same({ app: "A", summary: "x", at: 0 }, { app: "B", summary: "x", at: 0 }, 600000) &&
        !M.same({ app: "A", summary: "x", body: "1", at: 0 }, { app: "A", summary: "x", body: "2", at: 0 }, 600000) &&
        !M.same({ app: "A", summary: "x", at: 0 }, { app: "A", summary: "x", at: 600001 }, 600000) &&
        M.same({ app: "A", summary: "x", at: 0 }, { app: "A", summary: "x", at: 600000 }, 600000));
  // A press on a message with no action of its own brings its app's window forward.
  const ws = [{ id: 1, app_id: "org.gnome.Nautilus", focus_timestamp: { secs: 10, nanos: 0 } },
              { id: 2, app_id: "foot" }, { id: 3, app_id: "org.gnome.Nautilus", focus_timestamp: { secs: 20, nanos: 0 } },
              { id: 4, app_id: "signal" }, { id: 5, app_id: "" }];
  check("the window whose id is the desktop entry, the one used last among several",
        M.senderWindow(ws, "Files", "org.gnome.Nautilus.desktop").id === 3);
  check("an entry's last part finds a reverse-DNS id; an app's name finds a plain one",
        M.senderWindow(ws, "", "nautilus").id === 3 && M.senderWindow(ws, "Signal", "").id === 4);
  check("an app with no window open, or no name at all: none", M.senderWindow(ws, "Slack", "com.slack.Slack") === null && M.senderWindow(ws, "", "") === null && M.senderWindow(null, "x", "y") === null);
}

// Your work over niri's overview (Core/Work.qml): the numbers were measured on niri 26.04 in the VM.
{
  const W = load("shell/Look/Work.js"), like = (a, b, d) => Math.abs(a - b) <= d;
  const f = W.frame(1440, 900, 1, 0.22);
  check("four to a screen where niri draws them", f.w === 317 && f.h === 198 && f.pitch === 218 && like(f.x, 561, 1) && f.y === 351 && W.top(f, 0, 1) === 133);
  const q = W.frame(1536, 864, 1.25, 0.22);
  check("whole device pixels at 1.25", like(q.w * 1.25 % 1, 0, 1e-6) && like(q.pitch * 1.25 % 1, 0, 1e-6));
  let at = 0, v = 0, t = 0, high = 0;
  for (; t < 2; t += 1 / 60) { const s = W.slide(0, 0, 1, t); at = s.at; high = Math.max(high, at); if (s.done) break; }
  check("the slide arrives within half a second and never swings past", at === 1 && t < 0.5 && high <= 1);
  const half = W.slide(0, 0, 1, 0.05), on = W.slide(half.at, half.v, 2, 0);
  check("turned round halfway it goes on from where it is, as fast", near(on.at, half.at) && near(on.v, half.v));

  const ws = (id, name, active, win) => ({ id, idx: id, name, is_active: !!active, active_window_id: win ?? null });
  const wn = (id, space, col, app) => ({ id, workspace_id: space, app_id: app, layout: { pos_in_scrolling_layout: [col, 1], tile_size: [700, 800] } });
  const ag = (session, state, window, dir, more) => Object.assign({ session, name: "Claude Code", state, window, dir, changed: 1 }, more);
  const spaces = [ws(1, "Lisbon", false, 3), ws(2, null, true, 4), ws(3, null), ws(4, null)];
  const wins = [wn(1, 1, 2, "B"), wn(2, 1, 1, "A"), wn(3, 1, 3, "A"), wn(4, 2, 1, "T"), wn(5, 3, 1, "C")];
  const agents = [ag("a", "waiting", 1, "/h/Work/lisbon"), ag("b", "working", 4, "/h/Work/site"), ag("c", "idle", 4, "/h/Work/old")];
  const mins = { "n:Lisbon": 3, "i:2@s": 5, "i:2@other": 9 };
  const b = W.bands(spaces, wins, [5], agents, null, mins, "/h", "s", w => w.app_id);
  check("a band a workspace: work, minimised, the empty one", b.map(x => x.kind).join() === "work,work,aside,fresh" && b[2].aside === 1);
  check("a name of yours, else the agent's folder", b[0].name === "Lisbon" && b[0].yours && b[1].name === "Site" && !b[1].yours && b[1].known);
  check("the apps once each, in the order they stand", b[0].apps.join() === "A,B");
  check("the busiest agent speaks for it", b[1].agent.session === "b" && b[1].others === 1);
  check("minutes by name and by this niri's id alone", b[0].minutes === 3 && b[1].minutes === 5);
  check("a strip reaches as far as the columns before the one in use", b[0].reach === 1420 && b[3].reach === 0);
  check("a long name is cut after a word, a short one is whole", W.brief("Moving house and everything else", 24) === "Moving house and…" && W.brief("Lisbon", 24) === "Lisbon" && W.brief("x".repeat(30), 24).length === 25);
  check("your home and ~/Work name nothing", W.folder("/h", "/h") === "" && W.folder("/h/Work/", "/h") === "" && W.folder("/h/x/", "/h") === "X");
  check("what waits is said first", W.lead(b).why === "waits" && W.lead(b).band.id === 1);
  const c = W.bands(spaces, wins, [5], agents, { session: "b" }, null, "/h", "s", w => w.app_id);
  check("a question on the card before one in its own window", c[1].asking && W.lead(c).band.id === 2 && W.lead(c).many === 2);
  check("then an agent at work, then where you are", W.lead(b.slice(1)).why === "works" && W.lead(W.bands(spaces, wins, [], [], null, null, "/h", "s", w => w.app_id)).band.id === 2 && W.lead([]).band === null);
  check("whose question: its session, else the only one of that name, else nobody's", W.asker(agents, "c", "").session === "c" && W.asker(agents, "", "Claude Code") === null && W.asker(agents.slice(0, 1), "", "Claude Code").session === "a" && W.asker(agents, "gone", "Claude Code") === null);
  const plan = [..."ccipppp"].map((s, i) => ({ text: String(i + 1), state: { c: "completed", i: "in_progress", p: "pending" }[s] }));
  check("four steps: the one under way with what was before and comes next", W.steps(plan, 4).map(s => s.text).join("") === "1234" && W.reached(plan) === 3 && W.done(plan) === 2);
  check("the last step under way stays in sight, a short or missing plan is whole", W.steps(plan.map((s, i) => ({ text: s.text, state: i < 6 ? "completed" : "in_progress" })), 4).map(s => s.text).join("") === "4567" && W.steps(plan.slice(0, 2), 4).length === 2 && W.steps(undefined, 4).length === 0 && W.reached([]) === 0);
}

// Super+Tab (shell/Look/Recent.js).
{
  const R = load("shell/Look/Recent.js"), used = (id, secs) => ({ id, focus_timestamp: secs === null ? null : { secs, nanos: 5 } });
  const ids = R.order([used(1, 10), used(2, 30), used(3, null), used(4, 20), used(5, null)], 1).map(w => w.id);
  check("the one you are in, then the most recent, then those never used", ids.join() === "1,2,4,5,3");
  check("a tap goes to the one before, from an empty workspace to the last one, with Shift to the oldest", R.first(ids, 1, 1) === 2 && R.first([2, 4], -1, 1) === 2 && R.first(ids, 1, -1) === 3 && R.first([1], 1, 1) === 1 && R.first([], -1, 1) === -1);
  check("round and round, both ways; one that is gone starts again", R.step(ids, 3, 1) === 1 && R.step(ids, 1, -1) === 3 && R.step(ids, 9, 1) === 1 && R.step([], 1, 1) === -1);
  check("one that closes gives its place to the next, the last to the one before", R.heir(ids, [1, 2, 5, 3], 4) === 5 && R.heir(ids, [1, 2, 4, 5], 3) === 5 && R.heir([1], [], 1) === -1);
  check("typing: the best fit, the most recent of those alike, the one you are in last", R.best([1, 2, 4], { 1: 4, 2: 4, 4: 4 }, 1) === 2 && R.best([1, 2, 4], { 1: 2, 2: 2, 4: 3 }, 1) === 4 && R.best([1], { 1: 2 }, 1) === 1 && R.best([], {}, 1) === -1);
  const K = { copy: 0x10000cf, cut: 0x10000d0, paste: 0x10000e2 };
  check("a letter is a letter also when the keyboard made it copy, or gave it Ctrl", R.letter(K.copy, "", K) === "c" && R.letter(K.paste, "", K) === "v" && R.letter(83, "\x13", K) === "s" && R.letter(83, "s", K) === "s" && R.letter(0x424, "ф", K) === "ф" && R.letter(0xdc, "", K) === "ü");
  check("a key that types nothing is no letter", R.letter(0x1000012, "", K) === "" && R.letter(0x1000003, "\b", K) === "" && R.letter(0x1000021, "", K) === "");
  const H = load("shell/Look/Atlas.js").hit;
  check("a window by its app, its title, its place or its agent", H("fire", ["Firefox", "News"]) === 4 && H("news fire", ["Firefox", "News"]) === 2 && H("work wait", ["Terminal", "~/site", "Work", "Claude", "waiting"]) === 2 && H("fox", ["Firefox", "News"]) === 0 && H("", ["Firefox"]) === 0);
  check("a press as the keys write it, not an old one nor anything else", R.press("1000:app-previous", 1200).by === -1 && R.press("1000:app-previous", 1200).app && !R.press("1000:next", 1200).app && R.press("1000:next", 9000) === null && R.press("1000:quit", 1000) === null && R.press("next", 0) === null);
}

console.log("   " + n + " checks, " + failed + " failed");
process.exit(failed ? 1 : 0);
