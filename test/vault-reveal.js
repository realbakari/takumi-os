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
