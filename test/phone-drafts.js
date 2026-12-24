// Exercise the actual message handlers with reads and sends that finish out of order.
const assert = require("node:assert/strict");
const source = require("node:fs").readFileSync("shell/apps/Phone/PhoneState.qml", "utf8");
const reads = [], sends = [];
const state = {
    openThread: "", generation: 0, drafts: {}, pending: {}, messages: [], threads: [],
    notes: [], photos: [], picked: {}, shown: 0, said: "", busy: "", phoneArgs: ["--to", "A"],
    threadsJob: null, messagesJob: null, photosJob: null, notesJob: null, messagesLoading: false,
    threadsState: "", photosState: "", notesState: "", Sizes: { pageSize: 12 },
    get current() { return this.threads.find(t => String(t.thread) === this.openThread); },
    get sending() { return this.pending[this.openThread] || ""; },
    Words: { tr: s => s }, name: "A", can: () => true, say() {}, told() {},
    run(argv, done) { reads.push({ argv, done }); return {}; },
    act(_, argv, done) { sends.push({ argv, done }); }
};
const handlers = ["resetDevice", "readDevice", "saveDraft", "openConversation", "loadMessages", "loadThreads", "reply", "sendFiles", "sendCopied", "chooseFiles"];
const api = new Function("state", "with(state) {" + handlers.map(name => {
    const start = source.indexOf("    function " + name + "(");
    return source.slice(start, source.indexOf("\n    }", start) + 6);
}).join("\n") + "return {" + handlers.join(",") + "}}")(state);
api.loadThreads(true);
reads.shift().done(0, ['{"thread":1}', '{"thread":2}']);
api.saveDraft("1", "hello");
api.openConversation(2);
assert.equal(api.reply("hello"), false);
assert.equal(sends.length, 0);
reads.shift().done(0, ['{"body":"private"}']);
assert.equal(state.messages.length, 0);
assert.equal(reads[0].argv[4], "2");
reads.shift().done(0, []);
api.saveDraft("2", "hi");
assert.equal(api.reply("hi"), true);
assert.equal(sends[0].argv[3], "2");
api.openConversation(1);
assert.equal(state.sending, "");
sends.shift().done(1, [], []);
assert.equal(state.drafts["2"], "hi");
assert.equal(state.drafts["1"], "hello");
api.reply("hello");
api.saveDraft("1", "new words");
sends.shift().done(0, [], []);
assert.equal(state.drafts["1"], "new words");
api.resetDevice();
for (const read of reads) read.done(0, ['{"thread":1,"body":"private"}']);
assert.equal(state.messages.length, 0);
assert.equal(state.threads.length, 0);
assert.equal(Object.keys(state.drafts).length, 0);


// A chooser belongs to the phone it was opened for, even across a switch back.
reads.length = 0;
api.chooseFiles();
api.resetDevice();
state.phoneArgs = ["--to", "B"];
reads.shift().done(0, ["/private.pdf"]);
assert.equal(sends.length, 0);
api.chooseFiles();
reads.shift().done(1, ["/cancelled.pdf"]);
assert.equal(sends.length, 0);
api.chooseFiles();
reads.shift().done(0, ["/photo 1.jpg"]);
assert.deepEqual(sends.shift().argv, ["takumi", "phone", "send", "--to", "B", "/photo 1.jpg"]);
state.copied = ["/listed.pdf"];
api.sendCopied();
assert.deepEqual(sends.shift().argv, ["takumi", "phone", "send", "--to", "B", "/listed.pdf"]);
state.copied = [];
api.sendCopied();
state.can = () => false;
api.sendFiles(["/disconnected.pdf"]);
assert.equal(sends.length, 0);
