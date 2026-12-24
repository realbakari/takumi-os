// Exercise the selection functions from FilesModel, with each new view standing in
// for a sort, a filter or a watcher update. Qt normally evaluates these bindings.
const assert = require("node:assert/strict");
const fs = require("node:fs");
const paths = new Function(fs.readFileSync("shell/apps/Shared/DropFiles.js", "utf8") + "\nreturn paths;")();
assert.deepEqual(paths(undefined), []);
assert.deepEqual(paths(["file:///a%20b.png", "file://other.host/photo.png", "file://localhostX/tmp",
    "file:///bad%ZZ", "file:///bad%0Aname", "file:///bad%00name", "file:///bad%0Dname",
    "file:///ambiguous?x", "file:///ambiguous#x", "https://localhost/example",
    "FILE://LOCALHOST/tmp/%23good%3F%25.jpg"]), ["/a b.png", "/tmp/#good?%.jpg"]);
const src = fs.readFileSync("shell/apps/Files/FilesModel.qml", "utf8");
const hits = [], searchState = {
    seeking: true, folder: "/tmp", seekWords: "", get seekSaid() { return this.seekWords; },
    foundAt: 0, seekBusy: false, seekMore: true, seekPending: false, showHidden: false, Sizes: {seekMost: 50},
    foundList: { clear() { hits.length = 0; }, append(item) { hits.push(item); } },
    seeker: { running: false, signal() {} },
    seekTimer: { restart() { this.running = true; }, stop() { this.running = false; } }
};
const find = new Function("state", "with (state) {" + ["seek", "seekNow", "seekHeard", "endSeek"]
    .map(name => src.match(new RegExp("^    function " + name + "\\([\\s\\S]*?^    }", "m"))[0]).join("\n") +
    "; return {seek, seekNow, seekHeard, endSeek}; }")(searchState);
const hit = { event: "found", path: "/tmp/abc", name: "abc" };
find.seek("a"); find.seekNow(); find.seekHeard(hit);
assert.equal(hits.length, 1);
find.seek("ab"); find.seekHeard(hit);
assert.equal(searchState.foundAt, -1, "Enter while typing cannot open the old result");
find.seekNow(); find.seekHeard(hit);
assert.equal(hits.length, 0, "late output while stopping the previous search is ignored");
searchState.seeker.running = false;
find.seekNow(); find.seekHeard(hit);
assert.equal(hits.length, 1);
find.endSeek(); find.seekHeard(hit);
assert.equal(hits.length, 0, "Escape cancels pending results");
const view = new Function("items", "store", "showHidden", "order",
    src.match(/readonly property var view: \{([\s\S]*?)\n    \}/)[1]);
const folders = [["Desktop", 0], ["Documents", 1], ["Downloads", 2], ["Blocked", null], ["Work", 1]]
    .map(([name, count]) => ({ name, count, size: 0, kind: "folder" }));
const sorted = view([...folders, { name: "small", size: 5 }, { name: "large", size: 2321 }],
    { nameOrder: (a, b) => a.localeCompare(b) }, false, "size");
assert.deepEqual(sorted.map(item => item.name), ["Downloads", "Documents", "Work", "Desktop", "Blocked", "large", "small"]);
const state = {
    view: [], chosen: Object.create(null), cursorName: "", anchorName: "", peeking: false,
    get chosenItems() { return this.view.filter(i => this.chosen[i.name] === true); },
    get anchor() { return this.positions[this.anchorName] ?? -1; },
    get current() { return this.positions[this.cursorName] ?? -1; }
};
const functions = src.slice(src.indexOf("    function clearSelection()"), src.indexOf("    function targetPaths()"));
const positions = src.match(/readonly property var positions: (\{[\s\S]*?\n    \})/)[1];
const api = new Function("state", `with (state) {
    ${functions}
    function indices() ${positions}
    return {indices, pick, moveTo, toggle, clearSelection, reconcile, targets};
}`)(state);
function show(...names) {
    state.view = names.map(name => ({name}));
    state.positions = api.indices();
    api.reconcile();
}
show("a", "b", "c");
api.pick("a");
show("b", "c", "a");
assert.equal(state.current, 2);
api.moveTo(1, true);
assert.deepEqual(api.targets().map(i => i.name), ["c", "a"]);
show("b", "c");
assert.equal(state.anchor, 1);
api.moveTo(0, true);
assert.equal(api.targets().length, 2);
show("__proto__", "constructor");
assert.equal(state.current, -1);
api.pick("__proto__");
assert.equal(api.targets().length, 1);
api.toggle(0);
assert.equal(api.targets().length, 0);
api.toggle(1);
api.clearSelection();
assert.equal(state.current, -1);
assert.equal(api.targets().length, 0);

// Back and Forward restore the cursor by name, independent of row ordering.
const navigation = src.slice(src.indexOf("    function location()"), src.indexOf("    function up()"));
Object.assign(state, {back: [], forth: [], pendingSelect: "", watcher: {}, loaded: true,
    folder: "/a", items: [], renaming: "", finding: "", seeking: false, problem: "", withFor: ""});
const history = new Function("state", "with(state) {" + functions + navigation + "return {go, goBack, goForth};}")(state);
show("paper", "chapter");
api.pick("chapter");
history.go("/a/chapter");
show("one", "two");
api.pick("two");
history.goBack();
assert.equal(state.folder, "/a");
assert.equal(state.pendingSelect, "chapter");
show("chapter", "paper");
api.pick(state.pendingSelect);
assert.equal(state.current, 0);
history.goForth();
assert.equal(state.folder, "/a/chapter");
assert.equal(state.pendingSelect, "two");
show("one");
api.pick(state.pendingSelect);
assert.equal(state.current, -1);
