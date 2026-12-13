// Calculator's engine and its sheet transitions run without a compositor.
"use strict";
const assert = require("node:assert/strict");
const fs = require("node:fs");
const src = fs.readFileSync("shell/apps/Calc/Engine.js", "utf8").replace(/^\.pragma library/, "");
const Engine = new Function(src + "; return {evaluateSheet, sampleGraph, representations, scrubLine};")();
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
const qml = fs.readFileSync("shell/apps/Calc/CalcPage.qml", "utf8");
const state = {Engine, lines:["a=3","a * 2"], activeIdx:1, lensIdx:1, hideGraph:true, cleared:null,
    results:[], Qt:{callLater() {}}};
const methods = qml.slice(qml.indexOf("    function recompute("),qml.indexOf("    function copyText("));
const sheet = new Function("state","with(state) {" + methods + "return {clearSheet,undoClear,setLineText};}")(state);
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
console.log("   " + count + " Calculator checks");
