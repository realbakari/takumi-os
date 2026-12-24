// The live handlers from Ask, with a stand-in for Quickshell's process and Qt's card model.
const assert = require("node:assert/strict");
const history = require("node:fs").readFileSync("shell/apps/Ask/AskState.qml", "utf8");
const entries = [], runModel = {
    get count() { return entries.length; }, get: i => entries[i], remove: i => entries.splice(i, 1),
    insert: (i, row) => entries.splice(i, 0, row), setProperty: (i, k, v) => entries[i][k] = v,
    move: (from, to) => entries.splice(to, 0, entries.splice(from, 1)[0])
};
const sync = new Function("runModel", "runs", history.match(/    function sync\(\) \{([\s\S]+?)^    }/m)[1]);
sync(runModel, [{id:"one"}, {id:"two"}]);
const first = entries[0];
sync(runModel, [{id:"two"}, {id:"one", said:"Done"}]);
assert.deepEqual(entries.map(e => e.rid), ["two", "one"]);
assert.equal(entries[1], first);
assert.equal(JSON.parse(first.json).said, "Done");
const src = require("node:fs").readFileSync("shell/apps/Ask/Talk.qml", "utf8");
const cards = [], sent = [];
const state = {
    generation: 2, stopped: false, live: true, cards: [], question: null, note: "", lastLine: "",
    code: 0, ended: false, said: "", declined: false, wrong: false, pending: null,
    proc: { running: true, write: text => sent.push(text), signal: () => {} },
    killer: {restart() {}}, finished() {}, Words: {tr: text => text},
    cardModel: {append: row => cards.push(row), setProperty: (i,k,v) => {cards[i][k] = v;}}
};
const extract = (from,to) => src.slice(src.indexOf(from),src.indexOf(to));
const api = new Function("state", `with (state) {
    function waiting() ${extract("readonly property var waitingCard:", "    signal finished").split("waitingCard:")[1]}
    ${extract("function heard(", "    property bool stopped:")}
    ${extract("function terminate(", "    Timer { id: killer")}
    return {heard, reply, stop, finish, waiting};
}`)(state);
const step = (n, status) => api.heard("step " + JSON.stringify({n,state:status}),2);
api.heard("step null",2);
step(1,"done"); step(2,"waiting");
api.heard("secret Password",2);
assert.equal(api.waiting(),null);
api.heard("confirm Proceed?",2);
assert.equal(api.waiting().n,2);
api.reply("no"); api.reply("yes");
assert.deepEqual(sent,["no\n"]);
step(2,"skipped"); step(3,"running"); step(4,"queued");
api.stop();
step(3,"done");
api.finish(1);
assert.deepEqual(cards.map(row => JSON.parse(row.json).state),["done","skipped","interrupted","skipped"]);
assert.equal(state.cards[2].state,"interrupted");
assert.equal(api.waiting(), null);
Object.assign(state,{live:true,stopped:false,ended:false,said:"",generation:3});
api.heard("done stale",2);
api.heard("Connection failed",3);
api.finish(1);
assert.equal(state.said,"Connection failed");
Object.assign(state,{live:true,ended:false,said:"",lastLine:"",generation:4});
api.heard('card {"title":"Earlier result"}',4);
api.heard("The action did not finish. Nothing changed.",4);
api.finish(1);
assert.equal(state.said,"The action did not finish. Nothing changed.");
Object.assign(state,{live:true,ended:false,said:"",lastLine:"",generation:5});
api.heard("note Waiting for approval.",5);
api.finish(1);
assert.equal(state.said,"That did not work.");

// Partial answers cannot become new requests after a failed or stopped run.
const composer = require("node:fs").readFileSync("shell/apps/Ask/Composer.qml", "utf8");
const change = new Function("state", "with(state) " +
    composer.slice(composer.indexOf("onQuestionChanged: {") + "onQuestionChanged: ".length, composer.indexOf("    function focusField(")));
const draft = {input: {text: "unsent"}, question: {kind:"ask"}, masking:false};
change(draft);
assert.equal(draft.input.text, "");
draft.input.text = "partial answer";
draft.question = {kind:"ask"};
change(draft);
assert.equal(draft.input.text, "");
draft.input.text = "another answer";
draft.question = null;
change(draft);
assert.equal(draft.input.text, "unsent");
for (const kind of ["secret", "confirm"]) {
    draft.question = {kind};
    change(draft);
    assert.equal(draft.input.text, "");
    if (kind === "secret") draft.input.text = "unfinished password";
    draft.question = null;
    change(draft);
    assert.equal(draft.input.text, "unsent");
    assert.equal(draft.masking, false);
    assert.equal(draft.input.heldDraft, undefined);
}
draft.input.text = "";
draft.question = {kind:"secret"};
change(draft);
draft.input.text = "private";
draft.question = {kind:"ask"};
change(draft);
assert.equal(draft.input.text, "");
draft.question = null;
change(draft);
assert.equal(draft.input.text, "");
