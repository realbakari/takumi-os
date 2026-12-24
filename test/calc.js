// Calculator's engine and its sheet transitions run without a compositor.
"use strict";
const assert = require("node:assert/strict");
const fs = require("node:fs");
const src = fs.readFileSync("shell/apps/Calc/Engine.js", "utf8").replace(/^\.pragma library/, "");
const Engine = new Function(src + "; return {evaluateSheet, sampleGraph, representations, scrubLine};")();
const runIn = (line, deg) => Engine.evaluateSheet([line], deg)[0];
const run = line => Engine.evaluateSheet([line])[0];
let count = 0;
function check(actual, expected) {
    assert.deepEqual(actual, expected);
    count++;
}
for (const [line, answer] of [["-2^2",-4],["(-2)^2",4],["2^-3",0.125],["2^3^2",512],["-2^-2",-0.25],["-3!^2",-36],["-2 * -3^2",18],["200 + 10%",220]]) check(run(line).value, answer);
for (const n of [-65535, -42, 0, 42, 65535]) {
    const result = Engine.representations(n);
    check(run(result.hex).value, n);
    check(run(result.bin).value, n);
}
check(Engine.representations(0.0000000001).hex, "");
check(run("sqrt(-x)").graphable, true);
check(run("ln(-x-3)").graphable, true);
check(run("x + missing").graphable, false);
check(run("sqrt(-x^2 - 1)").graphable, false);
const curve = Engine.evaluateSheet(["a = 3", "a * sqrt(-x)"])[1];
check(Engine.sampleGraph(curve.expr, curve.scopeSnapshot, -1, 1, 3).map(p => p.y), [3,-0,null]);
for (const [line, steps, expected] of [
    ["rate = 1.99",1,"rate = 2.00"], ["2.00",-1,"1.99"], ["-.05",1,"-0.04"],
    ["x-2",1,"x-3"], ["1.50e-3",1,"1.51e-3"], ["0xAE",1,"0xAE"],
    ["x // 22",1,"x // 22"], ["-1.00",1,"-0.99"], ["1_000",1,"1_000"]
]) check(Engine.scrubLine(line, steps), expected);
// An answer as it is shown is read back: grouped thousands outside a function's brackets, where commas part numbers.
check(run("1,234,567,891").value, 1234567891);
check(run("1,234.5 * 2").formatted, "2,469");
check(run("max(1,234)").value, 234);
check(run("1,5").ok, false);
check(Engine.representations(1234567891).plain, "1234567891");
check(run(Engine.representations(run("1,234,567 * 1000").value).plain).value, 1234567000);
check([Engine.scrubLine("1,234.50 + 2", 1), Engine.scrubLine("total = 9,999", 1)], ["1,234.51 + 2", "total = 10,009"]);
// Units keep the names they are written with, whatever case they were typed in.
for (const [line, shown] of [["1000 mb in gb","1 GB"],["1,000 MB in GB","1 GB"],["212 f in c","100 °C"],["212°F in °C","100 °C"],
    ["2048 kib to mib","2 MiB"],["1 l in ml","1,000 mL"],["36 kmh in mps","10 m/s"],["120km in mi","74.5645430685 mi"]]) check(run(line).formatted, shown);
check(run("costs to min").ok, false);
// Why there is no answer: a sentence to translate, and what fills its placeholders.
for (const [line, error, args] of [["5/0","Nothing divides by zero",{}],["foo + 1","No number is called {name}",{name:"foo"}],
    ["sqrt","{name} needs a number in brackets",{name:"sqrt"}],["1 kg in m","{from} and {to} measure different things",{from:"kg",to:"m"}],
    ["2 +","Not finished",{}],["1,5","This does not read as a sum",{}]]) check([run(line).error, run(line).args], [error, args]);
// Angles: radians unless the sheet says degrees; a line with sin, cos or tan says it depends on which.
check([runIn("sin(30)", true).formatted, runIn("cos(60)", true).formatted, runIn("asin(0.5)", true).formatted, runIn("cos(90)", true).value], ["0.5","0.5","30",0]);
check([runIn("tan(90)", true).ok, run("sin(30)").value, run("sin(30)").angled, run("2 + 2").angled], [false, Math.sin(30), true, false]);
check(Engine.sampleGraph("sin(x)", {}, 0, 90, 2, true).map(p => p.y), [0, 1]);
const qml = fs.readFileSync("shell/apps/Calc/CalcPage.qml", "utf8");
const state = {Engine, lines:["a=3","a * 2"], activeIdx:1, lensIdx:1, hideGraph:true, cleared:null, degrees:false,
    results:[], Qt:{callLater() {}}};
const methods = qml.slice(qml.indexOf("    function recompute("),qml.indexOf("    function copyText("));
const sheet = new Function("state","with(state) {" + methods + "return {clearSheet,undoClear,setLineText,insertToken,backspaceToken};}")(state);
sheet.clearSheet();
check(state.lines, [""]);
sheet.clearSheet();
sheet.undoClear();
check(state.lines, ["a=3","a * 2"]);
check([state.activeIdx, state.lensIdx, state.hideGraph, state.results[1].value],[1,1,true,6]);
sheet.clearSheet();
sheet.setLineText(0, "5");
sheet.undoClear();
check(state.lines, ["5"]);
const editor = { selectionStart: 1, selectionEnd: 2 };
state.sheetList = { currentItem: { editor } };
sheet.setLineText(0, "123");
sheet.insertToken("+");
check([state.lines[0], editor.cursorPosition], ["1+3", 2]);
editor.selectionStart = editor.selectionEnd = 2;
sheet.backspaceToken();
check([state.lines[0], editor.cursorPosition], ["13", 1]);
editor.selectionStart = 0;
sheet.backspaceToken();
check([state.lines[0], editor.cursorPosition], ["", 0]);
// Feed the actual completion handler both outcomes. A request alone must never
// display "Copied", and a previous failure must clear when retrying.
const clip = {value:"", running:false, stdinEnabled:false};
const page = {copyFailed:false, copyFlash:"", clipProc:clip, flashTimer:{stop(){}, restart(){}}};
const request = qml.slice(qml.indexOf("    function copyText("), qml.indexOf("    Process {"));
const finish = qml.split("onExited: code => ")[1].split("    Timer {")[0].trim().slice(0,-1);
const copy = new Function("page","with(page) {" + request +
    "return {copyText,finish(code) {with (clipProc) " + finish + "}};}")(page);
copy.copyText("17");
check(page.copyFlash, "");
clip.running = false;
copy.finish(1);
check([page.copyFailed,page.copyFlash], [true,""]);
copy.copyText("42");
check([page.copyFailed,page.copyFlash], [false,""]);
clip.running = false;
copy.finish(0);
check([page.copyFailed,page.copyFlash], [false,"42"]);
// The sheet kept across closes: written whole, read back with what Clear took, and anything that is not a sheet ignored.
let disk = "";
const kept = {Engine, Qt:{callLater() {}}, lines:["rent = 2,400","rent * 12"], activeIdx:1, lensIdx:-1, hideGraph:false, showDeck:false,
    degrees:true, cleared:{lines:["old"], index:0, lens:-1, hidden:false}, restored:true, results:[],
    keptFile:{reload() {}, text() { return disk; }, setText(t) { disk = t; }}, keepSoon:{stop() {}}, makeKept:{running:false},
    revealLine() {}, recompute() { kept.results = Engine.evaluateSheet(kept.lines, kept.degrees); }};
const keeping = qml.slice(qml.indexOf("    function sheetLines("), qml.indexOf("    Component.onCompleted: restore()"));
const keeper = new Function("kept", "with(kept) {" + keeping + "return {keep, restore};}")(kept);
keeper.keep();
Object.assign(kept, {lines:[""], activeIdx:0, degrees:false, showDeck:true, cleared:null, restored:false});
keeper.restore();
check([kept.lines, kept.activeIdx, kept.degrees, kept.showDeck, kept.cleared.lines, kept.results[1].value, kept.restored, kept.makeKept.running],
      [["rent = 2,400","rent * 12"], 1, true, false, ["old"], 28800, true, true]);
for (const bad of ["", "not json", "{\"takumi\":\"calc\",\"lines\":[1,2]}", "{\"lines\":[\"9\"]}"]) {
    disk = bad;
    Object.assign(kept, {lines:[""], activeIdx:0, cleared:null});
    keeper.restore();
    check([kept.lines, kept.cleared], [[""], null]);
}
console.log("   " + count + " Calculator checks");
