// Replay the CLI's JSON through the same handlers the Files window uses.
const fs = require("node:fs");
const assert = require("node:assert/strict");
const src = fs.readFileSync("shell/apps/Files/FilesModel.qml", "utf8");
const handlers = src.slice(src.indexOf("    function failWords("), src.indexOf("    Process {\n        id: mover"));
const strings = fs.readFileSync("shell/Look/Words.js", "utf8").replace(/^\.pragma library/, "");
const W = new Function(strings + "\nreturn {tr, plural}")();
const Words = {tr: W.tr.bind(null, {}), n: W.plural.bind(null, {}, "en")};
function play(verb, events) {
    const state = {job: {verb, failed: 0}, folder: events[0].into, pendingSelect: "", moved: [],
        undos: [], moveFail: "", Words, words: text => { state.message = text; }};
    const hear = new Function("state", "with (state) {" + handlers + " return moverHeard; }")(state);
    events.forEach(hear);
    assert.equal(state.job.ended, true);
    return state;
}
const read = path => fs.readFileSync(path, "utf8").trim().split("\n").map(line => JSON.parse(line));
const copy = play("copy", read(process.argv[2]));
assert.match(copy.message, /2 items copied .*Saved as notes 3\.txt/);
assert.ok(copy.undos[0].copies.some(path => path.endsWith("/notes 3.txt")));
const events = read(process.argv[3]);
const move = play("move", events);
assert.match(move.message, /^Moved as big 2\.bin to /);
assert.equal(move.pendingSelect, "big 2.bin");
assert.equal(move.undos[0].moves[0].to, events.find(e => e.event === "item").to);
assert.equal(play("back", events).message, "Taken back");
const item = {event: "item", from: "/src/A", to: "/dst/A 2"};
const done = {event: "done", into: "/dst"};
assert.match(play("copy", [item, {...item, to: "/dst/A 3"}, done]).message, /2 names numbered/);
assert.match(play("copy", [item, {event: "failed", reason: "gone", from: "/src/B"}, done]).message,
    /Copied as A 2 .*B is no longer there/);
assert.equal(play("copy", [{...item, to: "/dst/A"}, done]).message, "1 item copied to dst");
