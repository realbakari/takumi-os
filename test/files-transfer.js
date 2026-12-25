// Replay the CLI's JSON through the same handlers the Files window uses.
const fs = require("node:fs");
const assert = require("node:assert/strict");
const src = fs.readFileSync("shell/apps/Files/FilesModel.qml", "utf8");
const handlers = src.slice(src.indexOf("    function failWords("), src.indexOf("    Process {\n        id: mover"));
const strings = fs.readFileSync("shell/Look/Words.js", "utf8").replace(/^\.pragma library/, "");
const W = new Function(strings + "\nreturn {tr, plural}")();
const Words = {tr: W.tr.bind(null, {}), n: W.plural.bind(null, {}, "en")};
function play(verb, events, positions = {}, exitCode = 0) {
    const state = {job: {verb, failed: 0}, folder: events[0].into, pendingSelect: "", moved: [],
        positions, pick: name => { state.picked = name; }, undos: [], moveErr: "", moveFail: "", Words, words: text => { state.message = text; }};
    const api = new Function("state", "with (state) {" + handlers + " return {moverHeard, finishTransfer}; }")(state);
    events.forEach(api.moverHeard);
    api.finishTransfer(exitCode);
    if (!exitCode) assert.equal(state.job.ended, true);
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

// Watcher arrives before the transfer's done event. The copy must be chosen
// immediately rather than waiting forever for another folder change.
const seen = play("move", events, {"big 2.bin": 0});
assert.equal(seen.picked, "big 2.bin");
assert.equal(seen.pendingSelect, "");

if (process.argv[4] === "--interrupted") {
    const root = process.argv[5], batch = read(root + "/events");
    assert.deepEqual(batch.map(e => e.event), ["start", "item"]);
    const empty = play("move", batch.slice(0,1), {}, 143);
    assert.equal(empty.undos.length, 0);
    assert.match(empty.message, /stopped/);
    const partial = play("move", batch, {}, 143);
    assert.equal(partial.undos.length, 1);
    assert.equal(partial.pendingSelect, "a 2.txt");
    assert.match(partial.message, /stopped.*Moved as a 2.txt/);
    // The process may already be idle while the previous job's handlers are draining.
    const next = src.slice(src.indexOf("    function nextTransfer()"), src.indexOf("    property string moveFail:"));
    const queue = {mover: {running:false}, job:partial.job, moved:partial.moved, moveErr:"", moveFail:"",
        transfers:[{argv:["takumi","files","paste","--json",root + "/to"], verb:"paste"}]};
    const pump = new Function("state", "with (state) {" + next + " return nextTransfer; }")(queue);
    pump();
    assert.equal(queue.transfers.length, 1);
    assert.equal(queue.moved.length, 1);
    queue.job = null;
    pump();
    assert.equal(queue.job.paste, true);
    assert.equal(queue.mover.running, true);
    const requests = [];
    partial.transfer = (argv, verb) => requests.push({argv, verb});
    const undo = src.slice(src.indexOf("    function undo()"), src.indexOf("    // --- Quick acts"));
    new Function("state", "with (state) {" + undo + " undo(); }")(partial);
    assert.deepEqual(requests, [{argv: ["takumi","files","move","--json","--as","a.txt",root + "/to/a 2.txt",root + "/from"], verb:"back"}]);
    const argv = requests[0].argv;
    const reply = require("node:child_process").execFileSync(argv[0], argv.slice(1), {encoding:"utf8"});
    assert.equal(play("back", reply.trim().split("\n").map(line => JSON.parse(line))).message, "Taken back");
} else if (process.argv[4]) {
    const batch = read(process.argv[4]);
    const pasted = play("copy", batch, {"draft 2.txt": 0});
    assert.equal(pasted.picked, "draft 2.txt");
    assert.match(pasted.message, /draft 2.txt .*missing.txt is no longer there/);
    const undo = src.slice(src.indexOf("    function undo()"), src.indexOf("    // --- Quick acts"));
    const run = (argv, callback) => {
        assert.deepEqual(argv, ["takumi", "files", "trash", "--json", batch[0].into + "/draft 2.txt"]);
        require("node:child_process").execFileSync(argv[0], argv.slice(1));
        callback([], 0, "");
    };
    Object.assign(pasted, {run, readPlaces() {}});
    new Function("state", "with (state) {" + undo + " undo(); }")(pasted);
    assert.equal(pasted.message, "Taken back");
    assert.equal(pasted.undos.length, 0);
}
