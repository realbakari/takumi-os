// Run the exact search transitions used by Radio against an out-of-order directory.
const assert = require("node:assert/strict");
const source = require("node:fs").readFileSync("shell/apps/Radio/RadioModel.qml", "utf8");
const body = source.slice(source.indexOf("    function failStart()"), source.indexOf("    Component.onCompleted"));
const finder = {running: false};
const state = {words: "", requested: "", failedStation: "", found: [], searchFailed: false,
    finder, Qt: {callLater: callback => callback()}};
state.store = state;
Object.assign(state, new Function("state", "with(state) {" + body + " return {search,startSearch,finishSearch,retry}; }")(state));
state.search("folk");
state.search("  jazz   live ");
assert.equal(state.requested, "folk");
finder.running = false;
state.finishSearch(0, '[{"id":"old"}]');
assert.deepEqual(state.found, []);
assert.deepEqual(finder.command, ["takumi","radio","find","--json","jazz","live"]);
finder.running = false;
state.finishSearch(1, "[]");
assert.equal(state.searchFailed, true);
state.retry();
assert.equal(finder.running, true);
finder.running = false;
state.finishSearch(0, '[{"id":"latest"}]');
assert.deepEqual(state.found, [{id:"latest"}]);
state.search("news");
state.search("");
finder.running = false;
state.finishSearch(1, "invalid");
assert.deepEqual(state.found, []);
assert.equal(state.searchFailed, false);
assert.equal(finder.running, false);

// An ordinary playback poll should not replace the rows a listener is using.
const previous = [{id:"station"}];
const live = {kept:previous, heard:previous, here:null, country:"", now:{}, starting:"station", startingName:"Station",
    startedAt:Date.now(), failedStation:"", failedName:"", Sizes:{startGrace:5000}, patience:{stop(){}}};
const playback = new Function("state", "with(state) {" + body + " return playback; }")(live);
playback({playing:true, station:{id:"other"}, kept:[{id:"station"}],heard:[{id:"station"}]});
assert.equal(live.starting, "station");
assert.equal(live.kept,previous);
assert.equal(live.heard,previous);
playback({playing:true, station:null});
assert.equal(live.now.station.id,"other");
// Playing is not started: only a decoded sound (a codec) is.
playback({playing:true, station:{id:"station"}, kept:[], heard:[{id:"other"}]});
assert.equal(live.starting,"station");
playback({playing:true, station:{id:"station"}, codec:"mp3", kept:[], heard:[{id:"other"}]});
assert.equal(live.starting,"");
assert.deepEqual(live.kept,[]);
assert.equal(live.heard[0].id,"other");

// A player that ended before any sound, past the grace, is a station that did not start.
live.starting = "dead"; live.startingName = "Dead FM"; live.startedAt = Date.now() - 6000;
playback({playing:false, station:null});
assert.equal(live.starting, "");
assert.equal(live.failedStation, "dead");
assert.equal(live.failedName, "Dead FM");

// Saved streams keep their identity, but their historical daily totals must not reappear.
const pageSource = require("node:fs").readFileSync("shell/apps/Radio/RadioPage.qml", "utf8");
const current = new Function("store", pageSource.match(/function currentStation\(s\) \{[\s\S]*?\n    \}/)[0] + "; return currentStation")(state);
const saved = {id:"abc", name:"Saved", listeners:43};
state.near = [{id:"abc", listeners:62}];
state.found = [];
assert.deepEqual(current(saved), {id:"abc", name:"Saved", listeners:62});
state.found = [{id:"abc", listeners:71}];
assert.equal(current(saved).listeners, 71);
assert.equal(current({id:"other",listeners:80}).listeners, 0);
assert.equal(current(null), null);
assert.equal(saved.listeners, 43);

playback({playing:false, here:{lat:1,lon:2}});
const originalHere = live.here;
playback({playing:false, here:{lat:1,lon:2}});
assert.equal(live.here, originalHere);
playback({playing:false});
assert.equal(live.here, null);
