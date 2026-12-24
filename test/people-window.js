// A form can display less than a vCard contains. Send only what was edited.
const assert = require("node:assert/strict");
const fs = require("node:fs");
const read = name => fs.readFileSync("shell/apps/People/" + name + ".qml", "utf8");
const editor = read("PersonEditor");
const sent = [];
const state = {
    was: "", wasName: "", bornWords: "", shownFields: {}, ready: true, scroller: {},
    Words: { day: text => text }, store: { save: p => sent.push(p) }
};
for (const key of ["name","role","city","email","phone","group","handle","birthday","notes"])
    state[key + "Field"] = { text: "", take() {} };
const api = new Function("state", "with (state) {" +
    editor.slice(editor.indexOf("    function open("), editor.indexOf("    Connections {")) +
    "return {open,save}; }")(state);
api.open({id: "p", name: "Ana", phone: "111", notes: "literal ¶ symbol\nextra information"});
state.phoneField.text = "222";
api.save();
assert.deepEqual(sent.pop(), {id: "p", phone: "222"});
state.notesField.text = "";
api.save();
assert.deepEqual(sent.pop(), {id: "p", phone: "222", notes: ""}, "clearing is a deliberate edit");
api.open(null);
state.nameField.text = "New contact";
api.save();
assert.equal(sent.pop().name, "New contact");

const events = [];
const model = {
    runCode: 0, runHeard: 2, busy: "save", runOut: {text: "{}"}, runErr: {text: ""},
    said: "", failed: false, Words: {tr: text => text}, read() {},
    finished: (...args) => events.push(args),
    runner: { command: ["takumi", "people", "remove", "old"] }
};
const finish = new Function("state", "with (state) {" +
    read("PeopleModel").match(/^    function finish\(\) \{[\s\S]*?^    }/m)[0] + "return finish; }")(model);
finish();
assert.deepEqual(events.pop(), ["save", false, ""], "malformed success cannot dismiss the editor");
model.busy = "remove";
finish();
const page = {chosen: "new", opened: true, editing: false, later() {}};
const done = new Function("page", "with (page) {" +
    read("PeoplePage").match(/^        function onFinished\(.*?\) \{[\s\S]*?^        }/m)[0] +
    "return onFinished; }")(page);
done(...events.pop());
assert.equal(page.chosen, "new", "removal must not deselect a different contact");
done("remove", false, "new");
assert.equal(page.opened, true);
done("remove", true, "new");
assert.equal(page.opened, false);
