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
  check("the day rail clamps to midnight and now",
        Atlas.minute(-0.1, 800) === 0 && Atlas.minute(0.5, 800) === 720 && Atlas.minute(1, 800) === 800);
  check("Earlier receives unambiguous local time", Atlas.stamp(9) === "00:09" && Atlas.stamp(1381) === "23:01");
  const d = Strip.destinations(spaces, "eDP-1", 1);
  check("where it can go: the other workspaces on its screen, a name by its name, the last empty one is New",
        d.map(x => x.label + "=" + x.ref).join(" ") === "Work=Work New=3");
  check("a workspace holds its windows, floating ones too, and no other's", Strip.held(ws2, 1) === 5 && Strip.held(ws2, 2) === 1 && Strip.held(null, 1) === 0);
  check("a workspace's word: its name or number, and what it holds",
        Strip.spaceWords(spaces[1], 3) === "Work · 3 windows" && Strip.spaceWords(spaces[0], 1) === "Workspace 1 · 1 window"
        && Strip.spaceWords(spaces[2], 0) === "Workspace 3 · nothing open" && Strip.spaceWords(null, 2) === "");
  const has = id => ["firefox", "foot", "org.gnome.Nautilus", "com.slack.Slack", "gimp", "obsidian", "zed"].includes(id);
  const everyday = ["firefox", "org.gnome.Nautilus", "foot", "org.gnome.TextEditor"];
  check("nothing opened yet: the everyday apps this computer has, in their order",
        Strip.favourites({}, everyday, has, 5).join(" ") === "firefox org.gnome.Nautilus foot");
  check("what you open most leads, then the everyday ones, never twice, at most five, only apps that are here, and not the Palette's other rows",
        Strip.favourites({ "app:gimp": 9, "app:com.slack.Slack": 4, "app:firefox": 4, "app:gone": 20, "theme:ion": 50, "app:zed": 0 }, everyday, has, 5).join(" ")
          === "gimp com.slack.Slack firefox org.gnome.Nautilus foot");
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

console.log("   " + n + " checks, " + failed + " failed");
process.exit(failed ? 1 : 0);
