// Exercise actual QML handlers with delayed reads, resized selections and background closures.
const assert = require("node:assert/strict");
const fs = require("node:fs");
function methods(path, names, state) {
    const source = fs.readFileSync("shell/apps/" + path + ".qml", "utf8");
    const body = names.map(name => {
        const match = source.match(new RegExp("^    function " + name + "\\(.*?(?:\\} *$|[\\s\\S]*?\\n    \\})", "m"));
        assert.ok(match, name);
        return match[0];
    }).join("\n");
    return new Function("state", "with (state) {" + body + "; return {" + names.join(",") + "};}")(state);
}

// Earlier keeps the selected local hour across both offset changes. Only
// the most recent day can consume the target selected from Horizon.
process.env.TZ = "America/New_York";
const state = { day: "", again: false, reader: {running: false}, target: 0, selected: -1, shown: [],
    filter: "all", filters: [{id: "all", kinds: []}], query: "", moments: [], current: null, info: {},
    readFailed: false, readWhy: "", loaded: true, action: 0, playhead: 0 };
const history = methods("Earlier/EarlierModel",
    ["keyOf","ymd","load","readDay","goDay","goTo","take","inDay","refilter","nearest"], state);
for (const [day, next] of [["2026-03-07","2026-03-08"], ["2026-10-31","2026-11-01"]]) {
    state.reader.running = false;
    state.playhead = new Date(day + "T16:12:00").getTime() / 1000;
    history.goDay(next);
    assert.equal(state.target, new Date(next + "T16:12:00").getTime() / 1000);
}
const target = new Date("2026-12-09T11:00:00").getTime() / 1000;
history.goTo(target, "all");
state.reader.running = false;
history.readDay(0, '{"moments":[]}', "");
assert.equal(state.target, target);
assert.equal(state.reader.command.at(-1), "2026-12-09");
state.reader.running = false;
history.readDay(1, "", "offline");
assert.equal(state.readFailed, true);
assert.equal(state.loaded, false);
history.readDay(0, JSON.stringify({moments:[{t: target}, {t: target + 300}]}), "");
assert.equal(state.selected, 0);
assert.equal(state.target, 0);
assert.equal(state.playhead, target);

// Background closure in a three-pane tab must leave the other branch alone.
const first = {destroy() {}}, second = {}, third = {};
const split = {isSplit: true, first, second, destroy() {}};
const top = {isSplit: true, first: split, second: third};
const tab = {tabId: 1, root: top, current: third};
first.parent = second.parent = split;
split.parent = third.parent = top;
top.parent = tab;
const shell = {tab, Qt: {callLater() {assert.fail("background pane stole focus");}}};
const term = methods("Terminal/TerminalPage", ["holderOf","panesOf","remove"], shell);
term.remove(first);
assert.equal(tab.current, third);
assert.equal(top.first, second);
assert.equal(second.parent, top);

// Preparing is the only question the user has already answered. Never
// auto-confirm a retry, in-place update or restart in an invisible window.
const replies = [];
const updates = {windowVisible: true, Words:{tr: t => t}, talk: {reply: s => replies.push(s)}};
const prompts = methods("Updates/UpdatesState", ["answerPrompt"], updates);
for (const visible of [true,false]) {
    updates.windowVisible = visible;
    for (const prompt of ["Prepare it?","Restart now?","Try again?","Update in place?"]) {
        updates.talk.question = {kind: "confirm", prompt};
        prompts.answerPrompt();
    }
}
assert.deepEqual(replies, ["yes","no","no","no","no"]);

// A measured full disk is distinct from a missing measurement.
const move = fs.readFileSync("shell/apps/MoveIn/MoveInState.qml", "utf8");
const fits = new Function("chosenBytes", "free", "return " + move.match(/readonly property bool fits: (.*)/)[1]);
assert.equal(fits(5, 0), false);
assert.equal(fits(5, -1), true);
assert.equal(fits(5, 5), true);
