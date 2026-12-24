// Replay the handle's real dispatch functions with a slow compositor.
const fs = require("node:fs");
const vm = require("node:vm");
const assert = require("node:assert/strict");
const qml = fs.readFileSync("shell/Core/Handle.qml", "utf8");
const writes = [], commands = [];
const grip = {
    shown: true, dragging: true, dragId: 42, target: {id: 42}, outstanding: 0,
    sent: {x: 0, y: 0}, moved: {x: 52.4, y: 4.8},
    Qt: { point: (x, y) => ({x, y}) },
    motion: { connected: true, flush() {}, write(line) {
        assert(line.endsWith("\n"));
        const {id, x, y} = JSON.parse(line).Action.MoveFloatingWindow;
        writes.push([id, x.AdjustFixed, y.AdjustFixed]);
    }},
    Quickshell: {execDetached: command => commands.push(Array.from(command))}
};
for (const fn of ["cancelDrag", "send"]) {
    const start = qml.indexOf("function " + fn + "(");
    assert(start >= 0);
    vm.runInNewContext(qml.slice(start, qml.indexOf("\n    }", start) + 6), grip);
}
grip.send(false);
grip.moved = {x: 180, y: -90};
grip.send(false);
assert.deepEqual(writes, [[42, 52, 5]]);
grip.moved = {x: -1.9, y: 9};
grip.send(true);
grip.send(true);
assert.deepEqual(writes, [[42, 52, 5], [42, -54, 4]]);
assert.equal(commands.length, 0);
grip.motion.connected = false;
grip.moved = {x: 10, y: 3};
grip.send(false);
assert.equal(commands.length, 0);
grip.send(true);
assert.deepEqual(commands, [["takumi", "window", "act", "shift", "42", "12", "-6"]]);
grip.target = {id: 43};
grip.moved = {x: 40, y: 50};
grip.send(true);
grip.cancelDrag();
grip.target = {id: 42};
grip.send(true);
assert.equal(commands.length, 1);
assert.equal(writes.length, 2);
