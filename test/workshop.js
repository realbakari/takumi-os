// The Workshop's own sums (shell/apps/Workshop/Read.js) under node: what an agent was doing at a moment, what a project's
// world shows, two agents in one file, the time bar, the arrow keys, and names that keep clear of each other. Prints how many.
const fs = require("fs"), path = require("path"), vm = require("vm");
const box = {}; vm.createContext(box);
vm.runInContext(fs.readFileSync(path.join(__dirname, "../shell/apps/Workshop/Read.js"), "utf8").replace(/^\.pragma.*$/m, "").replace(/^const /gm, "var "), box);
let n = 0; const bad = [];
const is = (what, got, want) => { n++; if (JSON.stringify(got) !== JSON.stringify(want)) bad.push(what + ": " + JSON.stringify(got) + ", not " + JSON.stringify(want)); };
const file = (t, rel, more) => Object.assign({ t, k: "file", rel, root: "/p", path: "/p/" + rel, how: "edit", add: 4, del: 1 }, more);
const a = [{ t: 10, k: "turn", goal: "Fix the total" }, file(20, "src/a.py"), { t: 30, k: "run", id: "1", what: "pytest", state: "now" }, { t: 40, k: "run", id: "1", what: "pytest", state: "bad", failed: 2 },
    { t: 50, k: "ask", what: "npm install", tool: "Bash" }, { t: 51, k: "ask", what: "wants you" }, { t: 60, k: "idle" }];
is("nothing said yet", box.know(a, 5).doing, "");
is("its goal, then thinking", [box.know(a, 12).goal, box.know(a, 12).doing], ["Fix the total", "think"]);
is("one run told twice is one run, with how it ended", box.know(a, 45).runs.map(r => [r.begun, r.end, r.state, r.failed]), [[30, 40, "bad", 2]]);
is("a notice does not hide the question", box.know(a, 55).ask.what, "npm install");
is("a run still open when the turn ended never said how it went", box.know([{ t: 1, k: "run", id: "x", what: "sleep", state: "now" }, { t: 2, k: "idle" }], 3).run.state, "left");
is("the past in its own words", [5, 12, 25, 45, 55, 65].map(t => box.state({}, box.know(a, t), true)), ["rest", "working", "working", "failed", "waiting", "rest"]);
is("a detected process promises no task or prompt", box.state({ observed: true }, box.know([], 5), false), "running");
is("now, by its card", [{ over: true }, { stopped: true }, { state: "waiting" }, { state: "idle" }, { state: "working" }].map(c => box.state(c, box.know(a, 25), false)), ["ended", "stopped", "waiting", "rest", "working"]);
const r = { one: [file(100, "src/a.py"), file(110, "b.md")], two: [file(400, "src/a.py", { add: 90, del: 10 })], "": [file(410, "c.txt", { add: null, del: null })] };
is("a file a mark, the oldest first, with everyone who changed it", box.changed(r, "/p", 500, 500).map(f => [f.rel, f.who.length, f.size]), [["b.md", 1, 5], ["src/a.py", 2, 105], ["c.txt", 0, 24]]);
is("after now, the clash is still not long ago", box.changed(r, "/p", Infinity, 500).find(f => f.rel === "src/a.py").who.length, 2);
is("another project's files stay there", box.changed(r, "/q", 500, 500), []);
const unusual = box.changed({ one: [file(1, "constructor"), file(2, "__proto__"), file(3, "toString")] }, "/p", 4, 4);
is("ordinary files with object property names still appear", box.marks(unusual, {}, 4, 9).map(m => [m.name, m.kind, m.now]),
    [["constructor", "ink", false], ["__proto__", "ink", false], ["toString", "ink", false]]);
is("two in one file is amber, the one changed now its agent's", box.marks(box.changed(r, "/p", 500, 500), { "b.md": "accent" }, 500, 9).map(m => m.kind), ["accent", "waiting", "ink"]);
is("a clash names the other one, and passes", [box.clash(r, "two", r.two[0], 405), box.clash(r, "two", r.two[0], 1400), box.clash(r, "one", r.one[1], 111)], ["one", "", ""]);
is("an agent stands where it last changed something", [box.home({ root: "/q" }, box.know(r.one, 500)), box.home({ root: "/q" }, box.know([], 5))], ["/p", "/q"]);
is("the bar is as long as the day needs", [60, 1801, 9000, 200000].map(d => box.span(0, d)), [1800, 7200, 28800, 86400]);
is("a place on the bar and back", [0, 90, 600, 1700].map(ago => Math.round(box.toAgo(box.toX(ago, 1800, 900), 1800, 900))), [0, 90, 600, 1700]);
is("its two ends", [box.toX(0, 1800, 900), Math.round(box.toX(1800, 1800, 900))], [900, 0]);
is("back a change, on a change, and past the last to now", [box.step(r, "", Infinity, -1), box.step(r, "", 110, -1), box.step(r, "", 100, 1), box.step(r, "", 400, 1), box.step({}, "", 5, -1)], [400, 100, 110, null, null]);
const taken = [], put = box.room([{ x: 100, y: 50, w: 60, left: 0, right: 400 }, { x: 100, y: 52, w: 60, left: 0, right: 400 }, { x: 100, y: 51, w: 500, left: 0, right: 400 }], taken, 16, 8);
is("names keep clear of each other, and one with no room is left out", [put[0].x, put[1].x, put[2], taken.length], [108, 32, null, 2]);
// Exercise the time bar while a lookup for the previous project is still active.
const model = fs.readFileSync(path.join(__dirname, "../shell/apps/Workshop/WorkshopModel.qml"), "utf8");
const calls = [], lookup = { running: false }, now = {
    view: 101, get past() { return this.view > 0; }, busy: "", moment: null, momentFor: "",
    momentRead: lookup, momentSoon: { restart() {} }, Qt: { callLater(fn) { fn(); } },
    run(what, args, undo) { calls.push({what, args, undo}); }, withWay: ""
};
vm.createContext(now);
for (const name of ["askMoment", "readMoment", "finishMoment", "putBack", "wayIn", "lostWatch"])
    vm.runInContext(model.match(new RegExp("    function " + name + "\\([\\s\\S]+?\\n    }"))[0], now);
const snapshot = "a".repeat(40), old = "b".repeat(40);
const wrapper = vm.runInNewContext(model.match(/readonly property string withWay: (.*)$/m)[1]);
const stamp = require("node:child_process").execFileSync("sh", ["-c", `
    takumi() {
        printf '%s\\n' 'takumi agent back ${old} /project\\ folder' > "$TAKUMI_UNDO_FILE"
        printf 'Restored\\n'
    }
` + wrapper, "_", "back", snapshot, "/project folder"], {encoding: "utf8"});
now.askMoment("/first"); now.readMoment();
now.askMoment("/second:folder"); now.readMoment();
is("a pending lookup keeps its key", lookup.key, "/first:101");
lookup.running = false; now.finishMoment(lookup.key, 0, snapshot + "\t100\t3");
is("old result dropped, current lookup scheduled", [now.moment, lookup.command.slice(-3)], [null, ["102", "--look", "/second:folder"]]);
lookup.running = false; now.finishMoment(lookup.key, 1, snapshot + "\t100\t3");
now.putBack();
is("failed preview is not actionable", calls.length, 0);
now.finishMoment(lookup.key, 0, snapshot + "\t100\t3");
now.putBack(); now.putBack();
is("restore once, with the selected project", calls.map(c => c.args.slice(-3)), [["back", snapshot, "/second:folder"]]);
is("undo uses the immutable pre-restore id", calls[0].undo(stamp), ["takumi", "agent", "back", old, "/second:folder"]);
is("no undo when the folder was unchanged", calls[0].undo("No changes"), null);
Object.assign(now, { beat: 1, agents: [{}], outside: [{}], records: {one: [{}]}, loaded: true, view: 120 });
now.lostWatch();
is("watch exit clears stale actions and exposes retry", [now.agents, now.outside, now.records, now.view, now.moment, now.loaded, now.failed], [[], [], {}, 0, null, false, true]);
if (bad.length) { console.error(bad.map(b => "   FAIL: " + b).join("\n")); process.exit(1); }
console.log(n);
