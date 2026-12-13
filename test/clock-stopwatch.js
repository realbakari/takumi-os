// A deterministic clock between display ticks. The latest lap appears first.
const assert = require("node:assert/strict");
const source = require("node:fs").readFileSync("shell/apps/Clock/ClockPage.qml", "utf8");
const body = source.slice(source.indexOf("    function toggleStopwatch()"), source.indexOf("    Timer {", source.indexOf("    function resetStopwatch()")));
let clock = 100;
const state = {swStartMs: 0, swAccumMs: 0, swNowMs: 0, swRunning: false, swLaps: [],
    Date: {now: () => clock},
    get swElapsedMs() { return this.swAccumMs + (this.swRunning ? Math.max(0,this.swNowMs-this.swStartMs) : 0); }};
const app = new Function("state", "with(state) {" + body + " return {toggleStopwatch,lapStopwatch,resetStopwatch}; }")(state);
app.toggleStopwatch();
clock = 121;
app.lapStopwatch();
app.lapStopwatch();
assert.deepEqual(state.swLaps, [{num:1,splitMs:21,totalMs:21}]);
clock = 140;
app.toggleStopwatch();
app.lapStopwatch();
assert.equal(state.swLaps.length,1);
clock = 1000;
app.toggleStopwatch();
clock = 1010;
app.lapStopwatch();
assert.deepEqual(state.swLaps[0], {num:2,splitMs:29,totalMs:50});
app.resetStopwatch();
assert.equal(state.swElapsedMs,0);
assert.deepEqual(state.swLaps,[]);
