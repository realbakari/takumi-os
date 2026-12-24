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
    appsLoaded: pane.showApps, arrived() {}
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
const grid = { gridOnly: true, generation: 4, rows: [1], acc: [1],
    debounce: { stop() { stopped++; } }, planTimer: { stop() { stopped++; } } };
for (const fn of ["refresh", "arrived", "fetchPlan"]) load("Providers", fn, grid);
grid.refresh();
grid.arrived();
grid.fetchPlan();
assert.equal(grid.generation, 5);
assert.equal(stopped, 2);
assert.equal(grid.rows.length + grid.acc.length, 0);
