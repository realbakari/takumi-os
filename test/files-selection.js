// Exercise the selection functions from FilesModel, with each new view standing in
// for a sort, a filter or a watcher update. Qt normally evaluates these bindings.
const assert = require("node:assert/strict");
const fs = require("node:fs");
const src = fs.readFileSync("shell/apps/Files/FilesModel.qml", "utf8");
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
