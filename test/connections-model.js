// Exercise the window with local fixtures. No sockets are opened.
const assert = require("node:assert/strict");
const source = require("node:fs").readFileSync("shell/apps/Connections/ConnectionsModel.qml", "utf8");
const body = source.slice(source.indexOf("    function far("), source.indexOf("    Process {"))
    .replace(/^    .*property .*$/gm, "");
const store = {held: false, chosen: "\n", seen: null, log: [], trend: [],
    Words: {tr: s => s}, Sizes: {kept: 100, logged: 200}, Style: {formatTime: () => "9:41 AM"}};
const model = new Function("store", "with(store){" + body + "return {filtered,take};}")(store);
const read = (...names) => model.take({links:names.map(program => ({program, kind: "self"}))});
read("constructor","__proto__","", "Music");
assert.equal(store.programs.length, 4);
assert.deepEqual(model.filtered(store.programs,"  UsI ").map(p => p.name), ["Music"]);
assert.deepEqual(model.filtered(store.programs,"not yours").map(p => p.name), [""]);
assert.equal(model.filtered(store.programs,"none").length, 0);
store.chosen = "Music";
store.held = true;
read("Files");
assert.equal(store.chosen, "Music");
assert.deepEqual(store.trend, [4]);
assert.deepEqual(store.log, []);
store.held = false;
read("Music","Music","Files");
assert.equal(store.chosen, "Music");
assert.equal(store.programs[0].count, 2);
read("Files");
assert.equal(store.chosen, "\n");
assert.deepEqual(store.trend, [4,3,1]);

const page = require("node:fs").readFileSync("shell/apps/Connections/ConnectionsPage.qml", "utf8");
const sentence = page.slice(page.indexOf("    function said("), page.indexOf("    Keys.onPressed:"));
const title = new Function("store", "Words", "beside", sentence + "return said();");
const words = {tr: s => s, n: (n, one, many) => (n === 1 ? one : many).replace("{n}", n)};
assert.equal(title(store, words, false), "1 connection");
read("Files", "Files");
assert.equal(title(store, words, false), "2 connections");
assert.equal(title(store, words, true), "2 connections · 1 program");
read();
assert.equal(title(store, words, false), "0 connections");
assert.equal(title(store, words, true), "Nothing is connected right now");

read("Music");
const before = store.log.length;
read("Music", "Music");
assert.equal(store.log.length, before + 1);
assert.equal(store.log[0].opened, true);
read("Music");
assert.equal(store.log.length, before + 2);
assert.equal(store.log[0].opened, false);
