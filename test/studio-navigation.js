// Exercise the same row navigation as the QML library, with uneven day groups.
const assert = require("node:assert/strict");
const source = require("node:fs").readFileSync("shell/apps/Studio/Library.qml", "utf8");
const methods = source.slice(source.indexOf("    function select("), source.indexOf("    // --- Words"));
const list = items => ({count: items.length, get: index => items[index]});
const state = {columns: 3, selected: "", current: null, asking: "", captures: [], byPath: {}, where: {}};
state.days = list([5, 1, 4].map((length, day) => {
    const items = Array.from({length}, (_, column) => {
        const path = day + "-" + column;
        const item = {path};
        state.byPath[path] = item;
        state.where[path] = [day, column];
        state.captures.push(item);
        return item;
    });
    return {items: list(items)};
}));
const api = new Function("state", "with (state) {" + methods + "return {stepRow, select}; }")(state);
api.select("0-2");
function move(direction, target) {
    api.stepRow(direction);
    assert.equal(state.selected, target);
    assert.equal(state.current.path, target);
}
move(-1, "0-2");
move(1, "0-4");
move(1, "1-0");
move(1, "2-0");
move(1, "2-3");
move(1, "2-3");
move(-1, "2-0");
move(-1, "1-0");
move(-1, "0-3");
state.columns = 1;
move(1, "0-4");
move(1, "1-0");
