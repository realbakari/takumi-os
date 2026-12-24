// Simulate two consecutive readings with reordered, vanished and recycled programs.
const assert = require("node:assert/strict");
const source = require("node:fs").readFileSync("shell/apps/Pulse/PulseModel.qml", "utf8");
const body = source.slice(source.indexOf("    function step("), source.indexOf("    Process {"));
const programs = source.match(/readonly property var programs: (.*)/)[1];
const sent = [];
const state = {
    chosenId: -1, byMemory: false, loaded: false, failed: false, now: null, patience: {stop() {}},
    past: [], beat: 0, titles: {}, Sizes: {kept: 60}, quitter: {set command(argv) { sent.push(argv); }, running: false}, said: "", saidFor: -1, saidHow: "", asked: null, opened: null,
    Words: {tr: (s, a) => s.replace(/\{(\w+)\}/g, (_, k) => a[k])},
    get chosen() { return this.programs.find(p => p.id === this.chosenId); },
    get programs() { return sorted(); },
    query: "",
    get found() { const q = this.query.trim().toLocaleLowerCase(); return q === "" ? this.programs : this.programs.filter(p => (p.name || "").toLocaleLowerCase().includes(q)); }
};
const sorted = new Function("state", "with(state){return () => " + programs + ";}")(state);
const model = new Function("state", "with(state){" + body + "return {step,quit,take,heard,lookAgain};}")(state);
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
model.quit(b.id, true); // no second signal while the first is in flight
assert.deepEqual(sent, [["takumi", "pulse", "quit", "12", "--start-ticks=70"]]);
state.quitter.running = false;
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
// A quit's last line is kept for its program; one still there after the wait is said, in amber.
state.chosenId = -1;
read(a, b);
state.chosenId = a.id;
model.quit(a.id, false);
assert.deepEqual(sent[sent.length - 1], ["takumi", "pulse", "quit", "11", "--start-ticks=50"]);
model.heard(0, "Asked firefox to quit (3 processes)\n", "");
state.quitter.running = false;
assert.equal(state.said, "Asked firefox to quit (3 processes)");
assert.equal(state.saidFor, 11);
assert.equal(state.saidHow, "");
read(a, b);
model.lookAgain();
assert.equal(state.saidHow, "late");
assert.match(state.said, /has not quit/);
// One that quit is not said again; a refused quit says its complaint, in red.
model.quit(a.id, false);
model.heard(0, "Asked it to quit (1 process)", "");
state.quitter.running = false;
read(b);
model.lookAgain();
assert.equal(state.saidHow, "");
state.chosenId = b.id;
model.quit(b.id, false);
model.heard(1, "", "The program could not be reached\n");
assert.equal(state.saidHow, "failed");
assert.equal(state.said, "The program could not be reached");
assert.equal(state.asked, null);
// The first reading with every program of yours is the one what changed is said against.
state.opened = null;
model.take({programs: [a], cpu: 1, mine: [[11, 50, "a"], [12, 70, "b"]]});
assert.deepEqual(state.opened, {"11:50": "a", "12:70": "b"});
model.take({programs: [a], cpu: 1, mine: [[11, 50, "a"]]});
assert.deepEqual(state.opened, {"11:50": "a", "12:70": "b"});

// Find: the arrows move among the programs found, and nothing else.
state.query = "";
model.take({programs: [{id: 1, name: "firefox", cpu: 9, memory: 1}, {id: 2, name: "foot", cpu: 3, memory: 1}, {id: 3, name: "fish", cpu: 1, memory: 1}], cpu: 13});
state.chosenId = -1; state.query = "f"; model.step(1);
assert.equal(state.chosenId, 1);
state.query = "foo"; state.chosenId = -1; model.step(1);
assert.equal(state.chosenId, 2, "only foot holds foo");
model.step(1);
assert.equal(state.chosenId, 2, "the end of what was found");
state.query = "";

// Names change only in the window and only for the system processes they describe.
const raw = [{...a, name: "niri", kind: "desktop"}, {...b, name: "Takumi", kind: "desktop"},
    {id: 2, name: "Linux", kind: "kernel"}, {id: 40, name: "niri", kind: "mine"}];
const reading = {programs: raw, cpu: 30};
model.take(reading);
assert.deepEqual(state.programs.map(p => p.name), ["Window manager", "Desktop shell", "System", "niri"]);
assert.deepEqual(reading.programs.map(p => p.name), ["niri", "Takumi", "Linux", "niri"]);
assert.equal(state.titles[a.id], "Window manager");
state.query = "manager";
model.step(1);
assert.equal(state.chosen.id, a.id);
const attempts = sent.length;
model.quit(a.id, true);
assert.equal(sent.length, attempts);

// The narrow title has room for the leading process and its share.
const pageSource = require("node:fs").readFileSync("shell/apps/Pulse/PulsePage.qml", "utf8");
const title = new Function("store", "now", "wide", "Words", pageSource.match(/function said\(\) \{[\s\S]*?\n    \}/)[0] + "; return said();");
assert.equal(title({share: v => v + "%"}, {programs:[{name:"Window manager",cpu:14}]}, false, state.Words), "Window manager · 14%");
assert.equal(title({}, {programs:[]}, false, state.Words), "The computer is resting");
