// A late app list and unrelated catalogue replies must not reset a grid.
const fs = require("node:fs");
const vm = require("node:vm");
const assert = require("node:assert/strict");
function load(file, name, scope) {
    const source = fs.readFileSync("shell/Core/" + file + ".qml", "utf8");
    const start = source.indexOf("function " + name + "(");
    assert(start >= 0);
    vm.runInNewContext(source.slice(start, source.indexOf("\n    }", start) + 6), scope);
}
const pane = { apps: [], browsing: true, browse: { currentIndex: 0 } };
load("Open", "showApps", pane);
const replies = {};
const source = {
    builtin: ["apps", "themes", "keys"].map(cached => ({cached, cmd: () => [cached]})),
    warming: {}, cache: {apps: [], themes: [], keys: []},
    start(provider, cmd, gen, done) {
        assert(!replies[provider.cached], "duplicate launch");
        replies[provider.cached] = rows => { delete replies[provider.cached]; done(rows); };
    },
    appsLoaded: pane.showApps, arrived() {}, toLearn: [], learner: {start() {}}
};
source.providers = source;
load("Providers", "warmCache", source);
source.warmCache("apps");
source.warmCache();
const themes = [{id: "theme:one"}];
replies.themes(themes);
const cards = source.cachedThemes;
const app = title => ({title, id: title, appIcon: "takumi-" + title});
replies.apps([app("B"), app("A")]);
replies.keys([{id: "key:open"}]);
const tiles = pane.apps;
assert.equal(tiles[0].icon, "takumi-A");
pane.browse.currentIndex = 1;
source.warmCache();
replies.themes([{id: "theme:one"}]);
replies.apps([app("B"), app("A")]);
assert.equal(pane.apps, tiles);
assert.equal(source.cachedThemes, cards);
source.warmCache("apps");
replies.apps([]);
assert.equal(pane.apps, tiles);
source.warmCache("apps");
replies.apps([app("B"), app("A"), app("AA")]);
assert.equal(pane.browse.currentIndex, 2);

// Opening directly to a grid cancels pending providers and plans. The grid
// already has the catalogue and no hidden results should be built underneath it.
let stopped = 0;
const grid = { gridOnly: true, query: "", generation: 4, rows: [1], acc: [1],
    debounce: { stop() { stopped++; } }, planTimer: { stop() { stopped++; } } };
for (const fn of ["refresh", "arrived", "fetchPlan"]) load("Providers", fn, grid);
grid.refresh();
grid.arrived();
grid.fetchPlan();
assert.equal(grid.generation, 5);
assert.equal(stopped, 2);
assert.equal(grid.rows.length + grid.acc.length, 0);

// Rapid trips back to the Palette reuse static indexes. Apps and failed
// reads still refresh, and explicit installs bypass the opening throttle.
let now = 10000;
const calls = [];
const opening = {
    Date: {now: () => now}, lastWarm: 0, cachedThemes: [{}],
    cache: {apps: [{}], commands: [{}], keys: [{}]}, warmCache: key => calls.push(key || "all"),
    recheck: {restart() { calls.push("later"); }}
};
load("Providers", "warmForOpening", opening);
opening.warmForOpening();
now += 150;
opening.warmForOpening();
now += 5000;
opening.warmForOpening();
opening.cache.keys = [];
opening.warmForOpening();
assert.deepEqual(calls, ["all", "apps", "all", "all"]);
load("Providers", "checkCatalogues", opening);
opening.checkCatalogues();
opening.cache.keys = [{}];
opening.checkCatalogues();
assert.deepEqual(calls.slice(-2), ["all", "later"]);

const emoji = {
    gridOnly: false, emojiOnly: true, query: "emoji", generation: 0, initialEmoji: [],
    fold: s => s.toLowerCase(), Rank: {settingsQuery: () => false},
    builtin: [{kind: "Emoji", cmd: q => q}], debounce: {stop() {}},
    planTimer: {stop() {}}, planProc: {running: true}, plan: ["old"],
    recheck: {stop() { calls.push("cancelled"); }},
    rank: r => r, start(prov, q, gen, done) { calls.push(q); done([{char: q}]); }
};
for (const fn of ["refresh", "suspend", "arrived"]) load("Providers", fn, emoji);
calls.length = 0;
for (const query of ["emoji", ":", "symbols", "emoji smile", ":sun", "emojis"]) {
    emoji.query = query;
    emoji.refresh();
    emoji.arrived(); // a late catalogue never replaces the emoji grid
}
assert.deepEqual(calls, ["emoji", "emoji smile", ":sun"]);
assert.equal(emoji.rows[0].char, "emoji");
const gen = emoji.generation;
emoji.suspend();
assert.equal(emoji.generation, gen + 1);
assert.equal(emoji.planProc.running, false);
assert.equal(emoji.plan.length, 0);
assert.equal(calls.at(-1), "cancelled");

// A single input change must identify both the grid and its filters.
// In particular the emoji shortcut never becomes a theme substring.
const ui = {};
load("Open", "gridFor", ui);
for (const q of [":", "emoji", "symbols", ":smile", "emoji sun"]) {
    assert.equal(ui.gridFor(q).page, "emoji");
    assert.equal(ui.gridFor(q).filter, undefined);
}
assert.equal(ui.gridFor("themes light").mode, "light");
assert.equal(ui.gridFor("dark mode").mode, "dark");
assert.equal(ui.gridFor("theme blue hour").filter, "blue hour");
assert.equal(ui.gridFor("wallpaper").page, "themes");
assert.equal(ui.gridFor("theme check").page, undefined);
assert.equal(ui.gridFor("my apps").page, "apps");

const home = {generation: 1, niri: {sharing: false}, homeAt: 0, homeEpoch: 0, homeRows: [],
    menuFor: () => [], rank: xs => xs,
    start(prov, cmd, gen, done) { replies[prov.kind] = done; }};
load("Providers", "readHome", home);
home.readHome(1);
replies.Start([]);
replies.Earlier([]);
home.niri.sharing = true;
replies.Again([{title:"private title"}]);
assert.equal(home.homeRows.length, 0);
delete replies.Again;
delete replies.Earlier;
home.readHome(1);
assert.equal(replies.Again, undefined);
assert.equal(replies.Earlier, undefined);
replies.Start([{title:"welcome"}]);
assert.equal(home.rows[0].title, "welcome");
home.readHome(1);
home.generation++;
replies.Start([]);
assert.equal(home.rows[0].title, "welcome");

const actions = [];
let cancelled = 0, released = 0;
const keys = { holdCheck: {stop: () => cancelled++}, keySeen: () => released++, Date: {now: () => 9000}, key: t => actions.push(t),
    core: {show: () => actions.push("open"), open_: n => actions.push(n), search: q => actions.push(q)}};
const listener = fs.readFileSync("shell/Sources/Companion.qml", "utf8");
const pos = listener.indexOf("function shortcut(");
assert.ok(pos >= 0);
vm.runInNewContext(listener.slice(pos, listener.indexOf("\n    }", pos) + 6), keys);
for (const line of ["20:apps", "8999", "8999:keys", "9000:emoji", "9000:open",
                    "9001:close", "9001:apps:extra", "bad:themes", "9001:quick"]) keys.shortcut(line);
assert.deepEqual(actions, [8999, "keys", ":", "open", "quick"]);

const local = {};
vm.runInNewContext(fs.readFileSync("shell/Look/Local.js", "utf8"), local);
assert.equal(local.fileUrl("/sky [1] #50%?.png"), "file:///sky%20%5B1%5D%20%2350%25%3F.png");
assert.equal(local.fileUrl("/photo%23"), "file:///photo%2523");
assert.equal(local.fileUrl(""), "");

assert.equal(cancelled, 4);
assert.equal(released, 4);

// Two rapid openings share a pending request. A previous window's late
// reply cannot become an action on the currently focused window.
const wins = [{id: 7, app_id: "a"}, {id: 8, app_id: "b"}];
const pending = [];
const menus = {niri: {windows: wins}, menuCache: {}, readingMenus: {}, menuProvider: {},
    gridOnly: true, start(prov, argv, gen, done) { pending.push(done); }};
load("Providers", "readMenu", menus);
menus.readMenu(wins[0]);
menus.readMenu(wins[0]);
menus.readMenu(wins[1]);
assert.equal(pending.length, 2);
pending[1](["second"]);
pending[0](["first"]);
assert.deepEqual(menus.menuRows, ["second"]);
assert.deepEqual(menus.menuCache[7], ["first"]);

// After expiry the previous rows are off-screen. Even an identical
// response must repopulate that list.
home.rows = [];
home.readHome(home.generation);
replies.Start([{title:"welcome"}]);
assert.equal(home.rows[0].title, "welcome");
const sameRows = home.rows;
home.readHome(home.generation, true);
replies.Start([{title:"welcome"}]);
assert.equal(home.rows, sameRows);

const faces = {DesktopEntries: {applications: {values: [{id: "takumi-files", name: "Files"}]}}};
load("../Look/Faces", "appOf", faces);
assert.equal(faces.appOf("org.quickshell", "Choose in Files", true), "takumi-files");
assert.equal(faces.appOf("org.quickshell", "Private.pdf", false), "takumi:Private.pdf");
assert.equal(faces.appOf("org.quickshell", "Private.pdf", true), "takumi:Takumi");

// A direct launch with a query must work without a second keystroke.
// Simulate the outer active binding still holding its old value.
const direct = {
    suspended: true, active: false, browsing: false, browsingThemes: false,
    checkCatalogues() {}, refresh() { direct.seen = !direct.gridOnly; }
};
const gridBinding = fs.readFileSync("shell/Core/Open.qml", "utf8").match(/^        gridOnly: (.+)$/m)[1];
direct.pane = direct;
Object.defineProperty(direct, "gridOnly", { get() { return vm.runInNewContext(gridBinding, direct); } });
load("Providers", "resume", direct);
direct.resume();
assert.equal(direct.seen, true);
direct.browsingThemes = true;
direct.resume();
assert.equal(direct.seen, false);

// A burst can move away before the recheck returns. Retain fresh rows
// for the next visit without painting over the query that replaced it.
home.readHome(home.generation, true);
home.generation++;
replies.Start([{title:"updated"}]);
assert.equal(home.rows, sameRows);
assert.equal(home.homeRows[0].title, "updated");
home.readHome(home.generation, true);
const stale = replies.Start;
home.homeEpoch++; // sharing starts and stops before the callback
stale([{title:"stale"}]);
assert.equal(home.homeRows[0].title, "updated");
home.readHome(home.generation, true);
const early = replies.Start;
home.readHome(home.generation, true);
replies.Start([{title:"latest"}]);
early([{title:"old"}]);
assert.equal(home.rows[0].title, "latest");

home.niri.sharing = false;
home.readHome(home.generation);
replies.Again([{title:"third"}]);
replies.Start([{title:"first"}]);
replies.Earlier([{title:"second"}]);
const ordered = home.rows;
assert.equal(ordered.map(x => x.title).join(), "first,second,third");
home.readHome(home.generation, true);
replies.Earlier([{title:"second"}]);
replies.Again([{title:"third"}]);
replies.Start([{title:"first"}]);
assert.equal(home.rows, ordered);
