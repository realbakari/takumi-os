// shell/Sources/ under node, for test/qml: the parts that act on what comes back from processes and from niri.
// The code is read out of the QML files themselves, so what passes here is what the shell runs.
//   node test/sources.js <scratch folder>
const fs = require("fs"), path = require("path"), cp = require("child_process");
const tmp = process.argv[2];
const fails = [];
function ok(what, cond) { if (!cond) fails.push(what); }
const read = f => fs.readFileSync(path.join(__dirname, "..", f), "utf8");

// The text of a block that opens on line i (its first "{") through the brace that closes it.
function block(lines, i) {
  let depth = 0, out = [];
  for (let j = i; j < lines.length; j++) {
    out.push(lines[j]);
    depth += (lines[j].match(/\{/g) || []).length - (lines[j].match(/\}/g) || []).length;
    if (depth === 0) return out.join("\n");
  }
  throw new Error("unbalanced block at line " + (i + 1));
}
function after(lines, from, re) { for (let j = from; j < lines.length; j++) if (re.test(lines[j])) return j; throw new Error("not found: " + re); }
// One-line functions of a QML object, as methods over state.
function oneLiners(src, names, state, globals) {
  for (const name of names) {
    const line = src.split("\n").find(l => new RegExp("^    function " + name + "\\(").test(l));
    if (!line) throw new Error("no function " + name);
    const body = line.trim().replace(/^function (\w+)\(/, "return function(");
    state[name] = new Function("state", ...Object.keys(globals), "with (state) { " + body + " }")(state, ...Object.values(globals));
  }
}

// ---- Poll.qml: the battery sum survives a read that is not a number
const poll = read("shell/Sources/Poll.qml"), pl = poll.split("\n");
const start = after(pl, 0, /^        command: \["sh", "-c",$/), end = after(pl, start, /\]$/);
const script = new Function("return " + pl.slice(start, end + 1).join("\n").replace(/^\s*command: /, ""))()[2];
const sys = path.join(tmp, "power_supply");
const run = () => {
  fs.writeFileSync(path.join(tmp, "poll.sh"), script.split("/sys/class/power_supply").join(sys));
  const env = { PATH: "/usr/bin:/bin", HOME: path.join(tmp, "home"), XDG_RUNTIME_DIR: path.join(tmp, "run") };
  try { return cp.execFileSync("sh", [path.join(tmp, "poll.sh")], { env, encoding: "utf8", stdio: ["ignore", "pipe", "ignore"] }).trim().split("\n").pop() ?? ""; }
  catch (e) { return "exit " + e.status + ": " + String(e.stdout || ""); }
};
const battery = (name, files) => {
  const d = path.join(sys, name);
  fs.mkdirSync(d, { recursive: true });
  for (const [k, v] of Object.entries(files)) fs.writeFileSync(path.join(d, k), v);
};
battery("BAT0", { capacity: "57\n", status: "Discharging\n", energy_now: "30000000\n", energy_full: "50000000\n" });
battery("BAT1", { capacity: "\n", status: "Unknown\n" });
let line = run();
ok("an empty capacity: the line still comes, with the other battery (" + line + ")", line.split("|").length === 13 && line.startsWith("57|Discharging|"));
fs.writeFileSync(path.join(sys, "BAT1", "capacity"), "90\n");
fs.writeFileSync(path.join(sys, "BAT1", "energy_now"), "busy\n");
fs.writeFileSync(path.join(sys, "BAT1", "energy_full"), "40000000\n");
line = run();
ok("an energy read that is not a number: the capacities' mean instead (" + line + ")", line.startsWith("74|Discharging|"));
fs.writeFileSync(path.join(sys, "BAT1", "energy_now"), "40000000\n");
line = run();
ok("two good batteries: by energy (" + line + ")", line.startsWith("78|Discharging|"));
fs.writeFileSync(path.join(sys, "BAT1", "energy_full"), "\n");
line = run();
ok("an empty energy_full: the capacities' mean (" + line + ")", line.startsWith("74|Discharging|"));

// ---- Poll.qml: a refresh asked for while a run is going is run after it, once
const later = [];
const ps = { proc: { running: false }, again: false };
oneLiners(poll, ["refresh", "ran"], ps, { Qt: { callLater: f => later.push(f) } });
ps.refresh();
ok("a refresh starts a run", ps.proc.running === true);
ps.refresh(); ps.refresh();
ok("refreshes mid-run are kept, not dropped", ps.again === true);
ps.proc.running = false; ps.ran(); later.splice(0).forEach(f => f());
ok("the run ends: one more starts", ps.proc.running === true && ps.again === false);
ps.proc.running = false; ps.ran(); later.splice(0).forEach(f => f());
ok("and then no more", ps.proc.running === false);
ok("the run's end is wired to it", /^        onExited: poll\.ran\(\)$/m.test(poll));

// ---- Notices.qml: do not disturb read again when it is toggled while the last read runs
const notices = read("shell/Sources/Notices.qml"), nl = notices.split("\n");
const nlater = [];
const ns = { probe: { running: false }, probeAgain: false, dnd: false };
oneLiners(notices, ["refreshDnd"], ns, {});
const exitText = block(nl, after(nl, after(nl, 0, /property Process probe/), /onExited: code => \{/)).trim().replace(/^onExited: /, "return ");
const probeExited = new Function("notices", "Qt", exitText)(ns, { callLater: f => nlater.push(f) });
ns.refreshDnd(); ns.refreshDnd();
ok("a toggle while the flag is being read is kept", ns.probe.running && ns.probeAgain);
ns.probe.running = false; probeExited(1); nlater.splice(0).forEach(f => f());
ok("and read again once the first read is done", ns.probe.running === true && ns.probeAgain === false);
ns.probe.running = false; probeExited(0); nlater.splice(0).forEach(f => f());
ok("the second read is the one that stays", ns.dnd === true && ns.probe.running === false);

// ---- Niri.qml: a closed window is never named as the focused one
const niriSrc = read("shell/Sources/Niri.qml"), xl = niriSrc.split("\n");
const onRead = new Function("niri", block(xl, after(xl, 0, /onRead: line => \{/)).trim().replace(/^onRead: /, "return "));
const niri = { workspaces: [], windows: [], focusedWindowId: -1, connected: false, casts: [], screenshot() {} };
const feed = ev => onRead(niri)(JSON.stringify(ev));
feed({ WindowsChanged: { windows: [{ id: 5, is_focused: true }, { id: 6, is_focused: false }] } });
ok("the full list names its focused window", niri.focusedWindowId === 5);
feed({ WindowClosed: { id: 5 } });
ok("the focused window closed: none is named, before niri says where focus went", niri.focusedWindowId === -1 && niri.windows.length === 1);
feed({ WindowFocusChanged: { id: 6 } });
feed({ WindowsChanged: { windows: [{ id: 6, is_focused: false }, { id: 7, is_focused: false }] } });
ok("a full list with no window focused (niri started again): none is named", niri.focusedWindowId === -1);
feed({ WindowOpenedOrChanged: { window: { id: 8, is_focused: true } } });
feed({ WindowClosed: { id: 6 } });
ok("another window closing leaves focus where it is", niri.focusedWindowId === 8);

// ---- Companion.qml: lines from an ear cancelled, or a voice stopped, do not move the face
const comp = read("shell/Sources/Companion.qml"), cl = comp.split("\n");
const handler = from => {
  const i = after(cl, after(cl, 0, from), /onRead: line => \{/);
  const text = /\}\s*\}\s*$/.test(cl[i]) && /SplitParser \{ onRead/.test(cl[i])
    ? cl[i].trim().replace(/^stdout: SplitParser \{ onRead: /, "return ").replace(/\s*\}$/, "")
    : block(cl, i).trim().replace(/^onRead: /, "return ");
  return new Function("companion", text);
};
const c = { mode: "listening", level: 0, detail: "", ear: { cancelled: false, heard: "", last: "" } };
const ear = handler(/property Process ear/)(c), mouth = handler(/property Process mouth/)(c);
ear("level 50");
ok("the ear moves the face while it listens", c.level === 0.5);
c.ear.cancelled = true; c.mode = ""; c.level = 0; c.detail = "";
ear("level 80"); ear("note Writing it down…"); ear("heard hello");
ok("a cancelled ear's last lines are dropped", c.level === 0 && c.detail === "" && c.ear.heard === "");
c.ear.cancelled = false; c.mode = "listening";
mouth("level 90");
ok("a voice stopped for listening does not move the wave", c.level === 0);
c.mode = "speaking"; mouth("level 90");
ok("the voice moves the face while it speaks", c.level === 0.9);

if (fails.length) { console.log(fails.map(f => "sources: " + f).join("\n")); process.exit(1); }
