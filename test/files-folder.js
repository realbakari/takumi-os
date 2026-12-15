// A folder's front stands at the contrast Files asks of it (Sizes.folderContrast) against the page, in a light
// and a dark theme: Kind.qml's own luminance() and inkFor(), run on two themes' background and foreground.
const fs = require("node:fs");
const src = fs.readFileSync("shell/apps/Files/Kind.qml", "utf8");
const body = src.slice(src.indexOf("    function luminance("), src.indexOf("    // Vector strokes"));
const want = Number(fs.readFileSync("shell/apps/Files/Sizes.qml", "utf8").match(/folderContrast: *([0-9.]+)/)[1]);
if (!(want >= 3)) process.exit(1);
const mix = (a, b, t) => ({ r: a.r * (1 - t) + b.r * t, g: a.g * (1 - t) + b.g * t, b: a.b * (1 - t) + b.b * t });
const rgb = v => ({ r: v[0] / 255, g: v[1] / 255, b: v[2] / 255 });
for (const [bg, fg] of [[[246, 241, 234], [42, 42, 42]], [[6, 9, 13], [201, 209, 217]], [[255, 255, 255], [0, 0, 0]]]) {
  const B = rgb(bg), F = rgb(fg);
  const Theme = { background: B, tint: a => Object.assign({}, F, { a }) };
  const Qt = { tint: (x, y) => mix(x, y, y.a) };
  const k = new Function("Theme", "Qt", body + "\nreturn { luminance, inkFor };")(Theme, Qt);
  const a = k.inkFor(want), l1 = k.luminance(mix(B, F, a)) + 0.05, l0 = k.luminance(B) + 0.05;
  const r = Math.max(l1, l0) / Math.min(l1, l0);
  if (r < want) { console.error(`${bg} on ${fg}: ${r.toFixed(2)}:1 at ${a.toFixed(3)}`); process.exit(1); }
}
