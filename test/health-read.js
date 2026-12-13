// A failed or malformed full check must leave the last valid sample intact.
const assert = require("node:assert/strict");
const source = require("node:fs").readFileSync("shell/apps/Health/HealthState.qml", "utf8");
const state = { areas: [], byId: {}, selected: "", summary: {}, now: 0, checkedAt: 0, loaded: false,
    Words: { tr: s => s, n: () => "Check" } };
const apply = new Function("state", "with(state) {" +
    source.slice(source.indexOf("    function apply("), source.indexOf("    Timer { interval: Sizes.refresh")) +
    "return apply}")(state);
const bad = ["{", "null", "{}", '{"areas":[]}', '{"areas":[null]}', '{"areas":[{"id":"load"}]}'];
for (const text of bad) assert.equal(apply(text, true), false);
assert.equal(state.loaded, false);
assert.equal(apply('{"areas":[{"id":"load","title":"Memory","status":"waits","line":"Low"}]}', true), true);
assert.equal(state.loaded, true);
assert.equal(state.summary.needs, 1);
const last = state.checkedAt;
for (const text of bad) assert.equal(apply(text, true), false);
assert.equal(state.checkedAt, last);
assert.equal(state.selected, "load");
assert.equal(state.summary.needs, 1);
assert.equal(apply('{"areas":[{"id":"load","title":"Memory","status":"ok"}]}', true), true);
assert.equal(state.summary.needs, 0);
