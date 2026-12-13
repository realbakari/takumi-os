// Run the exact search transitions used by Radio against an out-of-order directory.
const assert = require("node:assert/strict");
const source = require("node:fs").readFileSync("shell/apps/Radio/RadioModel.qml", "utf8");
const body = source.slice(source.indexOf("    function search(w)"), source.indexOf("    function size(n)"));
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
const live = {kept:previous, heard:previous, here:null, country:"", now:{}, starting:"station", failedStation:"", patience:{stop(){}}};
const playback = new Function("state", "with(state) {" + body + " return playback; }")(live);
playback({playing:true, station:{id:"other"}, kept:[{id:"station"}],heard:[{id:"station"}]});
assert.equal(live.starting, "station");
assert.equal(live.kept,previous);
assert.equal(live.heard,previous);
playback({playing:true, station:null});
assert.equal(live.now.station.id,"other");
playback({playing:true, station:{id:"station"}, kept:[], heard:[{id:"other"}]});
assert.equal(live.starting,"");
assert.deepEqual(live.kept,[]);
assert.equal(live.heard[0].id,"other");
