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

// A thumbnail for a previous capture with the same name can finish after a replacement.
const functions = source.slice(source.indexOf("    function parse("), source.indexOf("    function dayKey("));
const library = {maker:{running:false}, signature:"", loaded:false, recording:false, tried:{}, wanted:"",
    selected:"/same", current:null, where:{"/same":[0,0]}, byPath:{}, days:{get:()=>({items:{setProperty(){}}})}};
library.rebuild = items => { library.byPath["/same"] = items[0]; };
const update = new Function("library","with(library){" + functions + "return {apply,improve};}")(library);
const row = (time, size, thumbnail="") => ["/same","image",time,size,thumbnail,0,0,""].join("\t");
update.apply([row(10,20)]);
assert.equal(library.maker.running,true);
library.maker.running = false;
update.apply([row(10,20)]);
assert.equal(library.maker.running,false);
update.apply([row(10,30)]);
assert.equal(library.maker.running,true);
update.improve(row(10,20,"outdated"));
assert.equal(library.current.thumb,"");
update.improve(row(10,30,"current"));
assert.equal(library.current.thumb,"current");
