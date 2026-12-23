// Two neighbouring cities on the narrow and wide maps, with both city orders.
const assert = require("node:assert/strict");
const source = require("node:fs").readFileSync("shell/Look/Pins.js", "utf8").replace(/^\.pragma .*$/m, "");
const pins = new Function(source + "\nreturn {keep, pin}")();
const options = {dot: 2.5, tall: 14, gap: 14, tie: "grey"};
for (const [width, height] of [[484, 183], [568, 215]]) {
    for (const reverse of [false, true]) {
        const taken = [], labels = [], lines = [];
        const ctx = {
            measureText: () => ({width: 75}),
            beginPath() {}, arc() {}, fill() {}, stroke() {},
            moveTo(x, y) { this.from = {x, y}; },
            lineTo(x, y) { lines.push([this.from, {x, y}]); },
            fillText(name, x, y) { labels.push({name, x, y}); }
        };
        const cities = [["Tokyo 06:42", 139.7, 35.68], ["Seoul 06:42", 126.98, 37.56]]
            .map(([name, lon, lat]) => [name, (lon + 180) * width / 360, (78 - lat) * height / 136]);
        if (reverse) cities.reverse();
        for (const [, x, y] of cities) pins.keep(taken, height, x, y, options.dot);
        for (const [name, x, y] of cities) assert.ok(pins.pin(ctx, taken, width, height, x, y, name, options));
        assert.equal(labels.length, 2);
        assert.equal(lines.length, 2);
        for (const [a, b] of lines) for (const label of labels) {
            assert.ok(Math.max(a.x, b.x) < label.x || Math.min(a.x, b.x) > label.x + 75 ||
                Math.max(a.y, b.y) < label.y - 7 || Math.min(a.y, b.y) > label.y + 7, label.name);
        }
    }
}
