// Simulate two consecutive readings with reordered, vanished and recycled programs.
const assert = require("node:assert/strict");
const source = require("node:fs").readFileSync("shell/apps/Pulse/PulseModel.qml", "utf8");
const body = source.slice(source.indexOf("    function step("), source.indexOf("    Process {"));
const programs = source.match(/readonly property var programs: (.*)/)[1];
const sent = [];
const state = {
    chosenId: -1, byMemory: false, loaded: false, failed: false, now: null,
    past: [], beat: 0, titles: {}, Sizes: {kept: 60}, Quickshell: {execDetached: args => sent.push(args)},
    get chosen() { return this.programs.find(p => p.id === this.chosenId); },
    get programs() { return sorted(); }
};
const sorted = new Function("state", "with(state){return () => " + programs + ";}")(state);
const model = new Function("state", "with(state){" + body + "return {step,quit,take};}")(state);
const a = {id: 11, startTicks: 50, cpu: 20, memory: 100, kind: "mine"};
const b = {id: 12, startTicks: 70, cpu: 10, memory: 200, kind: "mine"};
const read = (...programs) => model.take({programs, cpu: 30});
read(a,b);
state.byMemory = true;
model.step(1);
assert.equal(state.chosen, b);
assert.deepEqual(state.now.programs, [a,b]);
state.byMemory = false;
read(b,a);
model.quit(a.id, true);
model.quit(b.id, false);
assert.deepEqual(sent, [["takumi", "pulse", "quit", "12", "--start-ticks=70"]]);
read({...b, startTicks: 71},a);
assert.equal(state.chosenId, -1);
model.quit(b.id, true);
model.step(1);
read(a);
assert.equal(state.chosenId, -1);
read({...a, kind: "desktop"});
model.step(1);
model.quit(a.id, true);
assert.equal(sent.length, 1);
