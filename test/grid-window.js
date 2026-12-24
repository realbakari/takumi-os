// Drive the real window model with engine replies, including the gap between
// committing a cell and finding out that the file or row moved.
const assert = require("node:assert/strict");
const fs = require("node:fs");
const vm = require("node:vm");
const source = fs.readFileSync("shell/apps/Grid/GridModel.qml", "utf8");
const requests = [];
const model = vm.createContext({
    engine: { running: true, write: line => requests.push(JSON.parse(line)) },
    clip: { running: false }, copied: null, copyTurn: 0,
    copying: false, afterCopy: null, pasting: false, afterPaste: null,
    count: 0, asked: {}, info: { revision: 3 }, waiting: null, afterEdit: null,
    openId: "Stock.grid", binned: "", turn: 0, leaving: false, switching: false,
    stuck: false, unkept: false, writeError: "", said: "", failed: false,
    quiet: { stop() {}, restart() {} }, Words: { tr: word => word }
});
// Top-level QML functions either fit on one line or end at the same indentation.
for (const fn of source.matchAll(/^    function \w+\(.*?\) \{(?:.*\}(?= *(?:\/\/.*)?$)|[\s\S]*?^    \})/gm)) {
    vm.runInContext(fn[0], model);
}
const reply = data => model.hear(JSON.stringify(data));
const answer = data => reply({ n: requests.at(-1).n, ok: true, ...data });
function clipboard(code) { model.clip.running = false; model.copyFinished(code); }
let copies = 0;
model.copy([0, 0, 0, 0], true, () => ++copies);
answer({ copied: "first" });
model.copy([1, 1, 1, 1], true, () => ++copies);
answer({ copied: "latest" });
assert.equal(model.clip.job.value, "first");
clipboard(0);
assert.equal(model.clip.job.value, "latest");
assert.equal(copies, 0, "a superseded copy is silent");
clipboard(1);
assert.equal(model.failed, true);
assert.equal(model.copied, null, "a failed clipboard write never authorizes moving source cells");
assert.equal(copies, 0);
model.copy([0, 0, 0, 0], true);
model.paste([[2, 1, 2, 1]]);
answer({ copied: "updated" });
assert.equal(requests.at(-1).do, "copy");
clipboard(0);
assert.equal(requests.at(-1).text, "updated");
assert.equal(requests.at(-1).move, true);
answer({ owed: false });
model.copy([0, 0, 0, 0], true);
model.paste([[3, 1, 3, 1]]);
model.open("Other.grid");
assert.equal(requests.at(-1).do, "copy", "a switch waits for the clipboard");
answer({ copied: "before switch" });
model.info.revision++;
clipboard(0);
assert.equal(requests.at(-1).revision, 3, "a delayed paste carries the original table revision");
answer({ missed: true });
assert.equal(requests.at(-1).do, "paste", "a rejected paste cancels the pending switch");
model.copy([0, 0, 0, 0], true);
model.paste([[2, 1, 2, 1]]);
model.quit(false);
answer({ copied: "cut" });
clipboard(1);
assert.equal(requests.at(-1).do, "copy", "a failed clipboard write cancels the pending close");
assert.equal(model.afterPaste, null);
model.copy([0, 0, 0, 0], true);
model.paste([[2, 1, 2, 1]]);
model.open("Other.grid");
answer({ copied: "cut" });
clipboard(0);
assert.equal(requests.at(-1).do, "paste");
answer({ owed: true });
assert.equal(requests.at(-1).do, "open", "a successful paste allows the pending switch");
answer({ ok: false });
model.info.revision = 3;
model.copy([0, 0, 0, 0], true);
model.cancelCopy();
answer({ copied: "one" });
assert.equal(model.copied, null, "a late reply cannot reinstate an escaped cut");
const paste = () => {
    model.change({ do: "paste", areas: [[1, 0, 1, 0]], text: "one" });
    answer({ owed: false });
    return requests.at(-1).move;
};
model.copy([0, 0, 0, 0], true);
answer({ copied: "one" });
clipboard(0);
model.cancelCopy();
assert.equal(paste(), false);
model.copy([0, 0, 0, 0], true);
answer({ copied: "one" });
clipboard(0);
assert.equal(paste(), true);
assert.equal(paste(), false);
reply({ kept: false, say: "Write failed" });
assert.equal(model.writeError, "Write failed");
for (const act of [() => model.quit(false), model.fresh, () => model.open("Other.grid"),
                   () => model.bring("import.csv"), () => model.remove("Stock.grid")]) {
    act();
    assert.ok(!requests.at(-1).leave, "a failed write must never authorize discard");
    answer({ ok: false, say: "Write failed" });
    assert.equal(model.leaving, false);
}
model.save();
assert.equal(requests.at(-1).do, "save");
const save = requests.at(-1).n;
reply({ kept: true });
reply({ n: save, ok: true });
assert.equal(model.writeError, "");
assert.equal(model.unkept, false);
model.put(2, 1, "25");
model.quit(false);
assert.equal(requests.at(-1).do, "set");
assert.equal(requests.at(-1).revision, 3);
answer({ missed: true });
assert.equal(requests.at(-1).do, "set", "a rejected draft cancels the pending close");
model.put(3, 1, "25");
model.open("Other.grid");
answer({});
assert.equal(requests.at(-1).do, "open");
answer({ ok: false });
model.quit(true);
assert.equal(requests.at(-1).leave, true);
model.engine.running = false;
let closed = false;
model.readyToQuit = () => { closed = true; };
model.quit(false);
assert.equal(closed, true, "the window can close after the engine exits");
console.log("   Grid window save, retry, discard and delayed edit replies passed");
