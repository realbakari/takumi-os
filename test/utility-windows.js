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

// The note is still editable during a summary. Discard an answer if the field was
// edited (even if it is empty again), the input method is busy or the session changed.
const focus = {busy: "", mode: "ended", session: {started: 10}, draftStarted: 0,
    draft: "Same", draftWhy: "", runCode: -1, runHeard: 0, runner: {}, runOut: {text: "Same"},
    runErr: {text: ""}, readState() {}, readWeek() {}, finished() {}};
const summary = methods("Focus/FocusModel", ["run", "summarise", "finish"], focus);
assert.ok(summary.summarise());
assert.equal(focus.draft, "");
assert.equal(summary.summarise(), false);
focus.runCode = 0;
focus.runHeard = 2;
summary.finish();
assert.equal(focus.draft, "Same");
const outcome = {enabled: true, awaitingDraft: true, store: focus, answer: {text: "Mine", input: {}}};
const field = methods("Focus/EndPage", ["receiveDraft"], outcome);
field.receiveDraft();
assert.equal(outcome.answer.text, "Mine");
outcome.answer.text = "";
field.receiveDraft();
assert.equal(outcome.answer.text, "");
outcome.awaitingDraft = true;
outcome.answer.input.inputMethodComposing = true;
field.receiveDraft();
assert.equal(outcome.answer.text, "");
outcome.awaitingDraft = true;
outcome.answer.input.inputMethodComposing = false;
field.receiveDraft();
assert.equal(outcome.answer.text, "Same");
assert.ok(summary.summarise());
focus.session.started++;
focus.runCode = 0;
focus.runHeard = 2;
summary.finish();
assert.equal(focus.draft, "");

// Selecting a new place during a slow forecast must never leave the old
// forecast under the new city's highlighted button, including after errors.
const weather = {ask: {}, place: "", requestedPlace: "", got: {place: "Home"}, problem: "",
    off: false, offset: 99, Words: {tr: t => t}};
const forecast = methods("Clock/WeatherPage", ["look", "finishLook"], weather);
forecast.look("Paris", true);
forecast.look("Rome", true);
forecast.look("Kyoto", true);
assert.equal(weather.got, null);
assert.equal(weather.ask.command.at(-1), "Paris");
weather.ask.running = false;
forecast.finishLook(1, "", "Paris offline");
assert.equal(weather.problem, "");
assert.equal(weather.ask.command.at(-1), "Kyoto");
weather.ask.running = false;
forecast.finishLook(1, "", "Kyoto offline");
assert.equal(weather.problem, "Kyoto offline");
assert.equal(weather.got, null);
forecast.look("Kyoto", true);
weather.ask.running = false;
const data = {place: "Kyoto", now:{}, unit:{}, sun:{}, moon:{}, wind:{}, rain:{}, air:{}, far:{},
    pressure:{}, uv:{}, days:[{}], hours:[{}], shown: false};
forecast.finishLook(0, JSON.stringify(data), "");
assert.deepEqual(weather.got, data);
forecast.look("Kyoto", true);
weather.ask.running = false;
forecast.finishLook(0, '{"now":{}}', "");
assert.ok(weather.problem);
assert.deepEqual(weather.got, data);
forecast.look("", false);
assert.equal(weather.ask.command.at(-1), "--if-on");
weather.ask.running = false;
forecast.finishLook(0, '{"shown":false}', "");
assert.deepEqual(weather.got, {shown: false});

// A slow fetch can outlive several check completions. Reread once instead of
// killing the old process, and never accept partial data from a failed command.
Object.assign(updates, {waitingAgain: false, lastAgain: false, waitingProc: {}, lastProc: {},
    loaded: false, waiting: {}, last: {}, readFailed: false, preparing: false, updating: false,
    watch: {}, pressedAt: 0, poller: {restart() {}}, talk: {start() {this.live = true;}}});
const changes = methods("Updates/UpdatesState", ["readWaiting", "readChanges", "prepare"], updates);
changes.readWaiting();
changes.readWaiting();
changes.readWaiting();
const empty = '{"count":0,"groups":[]}';
updates.waitingProc.running = false;
changes.readChanges(false, 0, empty);
assert.equal(updates.loaded, false);
assert.equal(updates.waitingProc.running, true);
updates.waitingProc.running = false;
changes.readChanges(false, 1, empty);
assert.equal(updates.readFailed, true);
changes.readChanges(false, 0, '{"count":0}');
assert.equal(updates.readFailed, true);
changes.readChanges(false, 0, empty);
assert.equal(updates.readFailed, false);
assert.equal(updates.waiting.count, 0);
changes.prepare();
assert.equal(updates.talk.live, true);
assert.equal(updates.watch.live, false);

// A direct speaker-to-headset change and a reconnect after a failed meter
// both need a fresh trace and a single reader for the new output.
const meter = {monitorRoute: "headset", peaks: [1], peak: 1, level: 1, heldPeak: 1,
    heldAt: 100, quiet: false, beat: 10, metered: true,
    meter: {stopping: false, running: true, signal(n) {assert.equal(n, 15); this.signalled = true;}}};
const deck = methods("Deck/DeckModel", ["resetMonitor"], meter);
deck.resetMonitor();
assert.equal(meter.meter.signalled, true);
assert.equal(meter.meter.stopping, true);
assert.deepEqual(meter.peaks, []);
assert.equal(meter.heldPeak, 0);
assert.equal(meter.quiet, true);
meter.meter.stopping = meter.meter.running = meter.metered = false;
meter.monitorRoute = "";
deck.resetMonitor();
assert.equal(meter.meter.running, false);
meter.monitorRoute = "speakers";
deck.resetMonitor();
assert.equal(meter.meter.running, true);
assert.equal(meter.metered, true);
