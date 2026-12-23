// A failed refresh must not discard playable rows or confuse a read error with an empty folder.
const assert = require("node:assert/strict");
const source = require("node:fs").readFileSync("shell/apps/Music/MusicModel.qml", "utf8");
const body = source.slice(source.indexOf("    function finishLibrary("), source.indexOf("    Component.onCompleted:"));
const state = {albums: [], songs: 0, seconds: 0, root: "", libraryFailed: false, reading: true, now:{playing:true}};
const finish = new Function("state","with(state){" + body + "return finishLibrary;}")(state);
const value = {albums: [{id: "album"}], songs:1, seconds:200, root:"music"};
finish(0,JSON.stringify(value));
assert.deepEqual(state.albums,value.albums);
assert.equal(state.reading,false);
for (const [code,text] of [[1,'{"albums":[]}'],[0,"{"],[0,"null"],[0,"{}"]]) {
    finish(code,text);
    assert.equal(state.libraryFailed,true);
    assert.deepEqual(state.albums,value.albums);
    assert.equal(state.songs,1);
}
finish(0,'{"albums":[]}');
assert.equal(state.libraryFailed,false);
assert.deepEqual(state.albums,[]);
assert.equal(state.songs,0);
assert.equal(state.now.playing,true);

// Round the duration once, including a carry across an hour boundary.
const duration = source.slice(source.indexOf("    function span("), source.indexOf("    function finishLibrary("));
const span = new Function("Words", duration + "return span;")({
    tr: (text, fields) => text.replace(/\{(\w+)\}/g, (_, key) => fields[key])
});
assert.equal(span(3569), "59 min");
assert.equal(span(3570), "1 h 0 min");
assert.equal(span(7199), "2 h 0 min");
assert.equal(span(7230), "2 h 1 min");
