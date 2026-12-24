// Replay a late response from the fake reveal command after the user has left.
const assert = require("node:assert/strict");
const src = require("node:fs").readFileSync("shell/apps/Vault/VaultModel.qml", "utf8");
const methods = src.slice(src.indexOf("    function reveal("), src.indexOf("    function make()"));
const reply = src.split("property Process showProc: Process {")[1].split("onStreamFinished: ")[1].split("\n")[0];
const state = {shown: "", shownId: "", showProc: {}, say: text => { state.notice = text; },
               Words: {tr: text => text}};
const api = new Function("model", "with (model) {" + methods +
    "return {show, hide, reply(text) " + reply + "}; }")(state);
api.show("sample");
api.hide();
api.reply("sample secret");
assert.equal(state.shown, "");
api.show("other");
assert.ok(state.notice);
api.reply("late response");
assert.equal(state.shownId, "");
state.showProc.running = false;
api.show("other");
api.reply("example\n");
assert.equal(state.shownId, "other");
assert.equal(state.shown, "example");
api.hide();
assert.equal(state.shown, "");

// While generation is in flight, only the latest controls may supply Copy or Save.
const generator = src.slice(src.indexOf("    function make()"), src.indexOf("    // A sealed copy:"));
const gen = new Function("state", "with(state){" + generator + "return {make,generated};}")(state);
Object.assign(state, { length: 20, symbols: true, makeAgain: false, makeProc: {}, made: "old", madeBits: 10 });
gen.make();
state.length = 24;
gen.make();
state.symbols = false;
gen.make();
state.makeProc.running = false;
gen.generated(0, JSON.stringify({value: "x".repeat(20), bits: 124}));
assert.equal(state.made, "");
assert.deepEqual(state.makeProc.command, ["takumi", "vault", "generate", "24", "--json", "--no-symbols"]);
state.makeProc.running = false;
gen.generated(0, JSON.stringify({value: "x".repeat(24), bits: 142}));
assert.equal(state.made.length, 24);
gen.make();
state.makeProc.running = false;
gen.generated(1, "");
assert.equal(state.made, "");
assert.equal(state.madeBits, 0);

// Leaving manual entry discards the entire draft, including the site and user of a previous code.
const source = require("node:fs").readFileSync("shell/apps/Vault/VaultPage.qml", "utf8");
const forms = source.slice(source.indexOf("    function discardDraft()"), source.indexOf("    Connections {"));
const page = {form: null, addingCode: false, askId: "", store: api, search: {visible: false}, mode: "codes"};
const editor = new Function("page", "with(page){" + forms + "return {switchPage,back,discardDraft};}")(page);
const code = ["codeText", "codeSite", "codeAccount"];
const login = ["nameField", "userField", "passField", "urlField", "seedField", "notesField"];
for (const fields of [code, login]) {
    for (const exit of [() => editor.back(), () => editor.switchPage("copy"), () => editor.discardDraft()]) {
        page.addingCode = fields === code;
        page.form = fields === login ? {id: "example"} : null;
        page.dropCode = fields === login;
        for (const field of fields) page[field] = {text: field, clear() { this.text = ""; }};
        exit();
        assert.equal(page.form, null);
        assert.equal(page.addingCode, false);
        assert.equal(page.dropCode, false);
        for (const field of fields) assert.equal(page[field].text, "");
    }
}

// A save only completes when both the command and its returned identifier
// agree. Invalid keys and failures leave the editor intact for correction.
const send = src.slice(src.indexOf("    function send("), src.indexOf("    // The clock the codes"));
const results = [];
Object.assign(state, {sendProc: {}, saving: false, refresh() {}, saved(id) { results.push(id); }});
const save = new Function("state", "with(state){" + send + "return {send,sent};}")(state);
for (const [status, out, err] of [[1,"12345678","invalid key"], [0,"bad response",""], [0,"12345678","duplicate"]]) {
    save.send(["takumi", "vault", "add-code"], {});
    assert.equal(state.saving, true);
    state.sendProc.running = false;
    save.sent(status, out, err);
    assert.equal(state.saving, false);
    assert.equal(state.notice, err || "That did not work");
}
assert.deepEqual(results, ["12345678"]);
