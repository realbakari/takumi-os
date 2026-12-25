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
ok("an empty capacity: the line still comes, with the other battery (" + line + ")", line.split("|").length === 14 && line.startsWith("57|Discharging|"));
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

// Replay focus and layout changes through the Core's bindings. A hidden capsule
// must not keep a compositor effect on the browser underneath.
{
  const lines = read("shell/Core/Core.qml").split("\n");
  const binding = name => block(lines, after(lines, 0, new RegExp(" " + name + ": "))).split(/: (.*)/s)[1];
  const hidden = binding("hidden"), front = binding("front"), whole = binding("whole"), filled = binding("filled"), resting = binding("resting"), withdrawn = binding("withdrawn"), overWork = binding("overWork");
  const blur = binding("BackgroundEffect.blurRegion"), margin = binding("edgeMargin");
  const inset = new Function("outputWidth", "rest", "Style", binding("sideInset"));
  const marginFor = (w, row, scale = 1, softwareDrawing = true) =>
    inset(w, {implicitWidth: row}, {softwareDrawing, space: n => n * scale});
  ok("software drawing skips empty sides but leaves a wide status row intact",
     marginFor(1920, 760) === 440 && marginFor(1920, 1500) === 146);
  ok("narrow screens, large controls and accelerated output retain the entire surface",
     !marginFor(960, 780) && !marginFor(1920, 760, 2) && !marginFor(1920, 760, 1, false));
  const check = new Function("niri", "output", "Style", "Theme", "noticing", "open", `
    const approving = false, voicing = false, width = 1040, outputWidth = 1366, height = 52, glass = {};
    const asking = false, aside = false, handsHere = false, handing = false, handsFace = { hearing: false };
    const front = (() => ${front})();
    const whole = ${whole};
    const filled = (() => ${filled})();
    const hidden = (() => ${hidden})();
    const overWork = ${overWork};
    const win = { approving, voicing, noticing, open, hidden, overWork };
    const resting = ${resting};
    win.withdrawn = ${withdrawn};
    return { effect: !!(${blur}), offscreen: (${margin}) < 0, hidden };
  `);
  oneLiners(niriSrc, ["focusedWindow"], niri, {});
  const style = { glow: true, gap: 10, niriGap: 10, coreTucked: false, workView: false };
  const theme = { glassAllowed: true };
  const state = (output = "eDP-1", noticing = false, open = false) => check(niri, output, style, theme, noticing, open);
  const absent = () => state().offscreen && !state().effect;
  feed({ WorkspacesChanged: { workspaces: [{id: 1, output: "eDP-1"}] } });
  feed({ WindowOpenedOrChanged: { window: {id: 8, workspace_id: 1, is_focused: true, is_fullscreen: true} } });
  ok("fullscreen clears blur before tile size arrives, only on the affected output", absent() && state("DP-1").effect);
  ok("a notice or opened Palette can return over fullscreen", state("eDP-1", true).effect && state("eDP-1", false, true).effect);
  feed({ WindowOpenedOrChanged: { window: {id: 8, workspace_id: 1, is_focused: true, layout: {tile_size: [1346, 720]}} } });
  ok("maximising with a layout gap leaves no Core blur", absent());
  feed({ WindowLayoutsChanged: {changes: [[8, {tile_size: [1100, 720]}]]} });
  ok("a window wider than the panel buffer still leaves the Core visible", !state().offscreen);
  feed({ WindowLayoutsChanged: {changes: [[8, {tile_size: [700, 720]}]]} });
  ok("restoring the browser brings back the capsule and blur", !state().offscreen && state().effect);
  feed({OverviewOpenedOrClosed: {is_open: true}});
  ok("overview clears blur without reclaiming the layout gap", absent() && !state().hidden);
  style.workView = true;
  ok("over your work the capsule stays, and the layout gap with it", !state().offscreen && state().effect && !state().hidden);
  feed({ WindowOpenedOrChanged: { window: {id: 8, workspace_id: 1, is_focused: true, is_fullscreen: true} } });
  ok("over your work it stays for a full-screen window too, and takes no room back from it", !state().offscreen && state().hidden);
  feed({ WindowOpenedOrChanged: { window: {id: 8, workspace_id: 1, is_focused: true, layout: {tile_size: [700, 720]}} } });
  style.workView = false;
  feed({OverviewOpenedOrClosed: {is_open: false}});
  style.coreTucked = true;
  ok("whole screen mode also clears blur", absent());
  style.coreTucked = false;
  theme.glassAllowed = false;
  ok("an opaque theme restores controls without blur", !state().offscreen && !state().effect);
}

// ---- Companion.qml: lines from an ear cancelled, or a voice stopped, do not move the face
const comp = read("shell/Sources/Companion.qml"), cl = comp.split("\n");
const handler = from => {
  const i = after(cl, after(cl, 0, from), /onRead: line => \{/);
  const text = /\}\s*\}\s*$/.test(cl[i]) && /SplitParser \{ onRead/.test(cl[i])
    ? cl[i].trim().replace(/^stdout: SplitParser \{ onRead: /, "return ").replace(/\s*\}$/, "")
    : block(cl, i).trim().replace(/^onRead: /, "return ");
  return new Function("companion", "Words", text);
};
const c = { mode: "listening", level: 0, detail: "", ear: { cancelled: false, heard: "", last: "" } };
const readCore = handler(/property Process ear/)(c, {tr:x=>"local "+x}), mouth = handler(/property Process mouth/)(c);
readCore("level 50");
ok("the ear moves the face while it listens", c.level === 0.5);
c.ear.cancelled = true; c.mode = ""; c.level = 0; c.detail = "";
readCore("level 80"); readCore("note Writing it down…"); readCore("heard hello");
ok("a cancelled ear's last lines are dropped", c.level === 0 && c.detail === "" && c.ear.heard === "");
c.ear.cancelled = false; c.mode = "listening";
mouth("level 90");
ok("a voice stopped for listening does not move the wave", c.level === 0);
c.mode = "speaking"; mouth("level 90");
ok("the voice moves the face while it speaks", c.level === 0.9);

// Ask and Core. Execute the same handlers as the window, with delayed
// process exits so cancellation can land between exit and a queued restart.
{
  const later = [];
  const Qt = {callLater: f => later.push(f), Key_Return: 1, Key_Enter: 2, Key_Escape: 3};
  function bind(file, state, names) {
    const lines = read("shell/" + file + ".qml").split("\n");
    for (const name of names) {
      const source = block(lines, after(lines, 0, new RegExp("^    function " + name + "\\(")));
      state[name] = new Function("state", "Qt", "with(state){ return " + source + " }")(state, Qt);
    }
    return (re, args) => {
      const source = block(lines, after(lines, 0, re));
      return new Function("state", "Qt", ...args, "with(state)" + source.slice(source.indexOf("{"))).bind(null, state, Qt);
    };
  }
  const recall = {canRecall: false, input: {text: "draft", maximumLength: 32}, focusField() { this.focused = true; }};
  bind("apps/Ask/Composer", recall, ["recall"]);
  recall.recall("previous");
  ok("history never replaces an active draft", recall.input.text === "draft");
  recall.canRecall = true;
  recall.input.text = "";
  recall.recall("x".repeat(33));
  ok("history never truncates a request", !recall.input.text);
  recall.recall("previous");
  ok("recalling a request only fills the field", recall.input.text === "previous" && recall.focused);

  Object.assign(Qt, {ControlModifier: 16, Key_P: 80, Key_F: 70, Key_E: 69, Key_N: 78});
  const focus = {sessionView: {enabled: true}, mode: "running",
    store: {busy:"", session:{quiet: false}, pause: () => focus.mode = "paused", resume: () => focus.mode = "running"}};
  const pause = bind("apps/Focus/FocusPage", focus, [])(/Keys.onPressed:/, ["event"]);
  const key = {modifiers: Qt.ControlModifier, key: Qt.Key_P};
  pause(key); pause({...key, isAutoRepeat: true});
  ok("holding pause toggles a session only once", focus.mode === "paused");
  pause(key);
  focus.store.session.quiet = true;
  pause(key);
  ok("resume works but quiet-only mode cannot pause", focus.mode === "running");

  const people = {ready:true, broken:false, editing:true, store:{busy:""}, personView:{asking:false},
    add: () => people.added = true, change: () => people.changed = true};
  const personKey = bind("apps/People/PeoplePage", people, [])(/Keys.onPressed:/, ["event"]);
  personKey({...key, key: Qt.Key_N});
  ok("a new contact cannot displace an edit", !people.added);
  people.editing = false;
  personKey({...key, key: Qt.Key_E});
  ok("edit opens the chosen person", people.changed);

  const calendar = {pane:{writing:true}, mode:"month", page:{settle:()=>{}}};
  bind("apps/Calendar/CalendarPage", calendar, ["go"]);
  calendar.go("week", "");
  ok("switching views cannot discard an event draft", calendar.mode === "month");
  calendar.pane.writing = false;
  calendar.go("week", "");
  ok("switching views works after closing the form", calendar.mode === "week");
  later.shift()();

  const style = {};
  bind("Look/Style", style, ["repeatedAction"]);
  for (const key of [1,2,3,4]) {
    ok("a new key works", !style.repeatedAction({key, isAutoRepeat:false}));
    ok("held actions are swallowed, navigation repeats", style.repeatedAction({key, isAutoRepeat:true}) === (key !== 4));
  }
  const field = {input:{text:"draft"}, masking:false, question:{kind:"secret"}};
  const change = bind("apps/Ask/Composer", field, [])(/onQuestionChanged: /, []);
  change();
  ok("a password starts empty and masked", field.masking && !field.input.text);
  field.input.text = "sensitive";
  field.question = null;
  change();
  ok("interrupted password restores only the original request",
    field.input.text === "draft" && !field.masking && field.input.heldDraft === undefined);
  field.input.text = "";
  field.question = {kind:"secret"};
  change();
  field.input.text = "sensitive";
  field.question = null;
  change();
  ok("interrupted password cannot become a new request", !field.input.text && !field.masking);

  const core = {answer:{text:"temporary"}, reveal:true, talk:{step:{kind:"secret"}}, talker:{
    write: value => ok("mask restored before sending", value === "temporary\n" && !core.reveal && !core.answer.text)
  }};
  bind("Core/Open", core, ["reply"]);
  core.reply(core.answer.text);
  ok("a new prompt cannot inherit Reveal", !core.reveal && !core.answer.text && !core.talk.step);

  const inputLines = [], sent = [], signals = [];
  const recorder = {running:false, signal:n=>signals.push(n), write:text=>inputLines.push(text)};
  const ear = {mode:"", level:0, heardWords:"", problem:"", needsSetup:false, cancelled:false,
    starting:false, pending:"", proc:recorder, heard:t=>sent.push(t), Words:{tr:x=>"local "+x}};
  ear.ear = ear;
  const mic = bind("apps/Ask/Ear", ear, ["begin","release","dismiss","cancel"]);
  const started = mic(/onStarted:/, []), readMic = mic(/onRead:/, ["line"]);
  const exited = mic(/onExited:/, ["exitCode"]);
  function endMic(code) { recorder.running = false; exited(code); }
  ear.begin(true); ear.release(true);
  ok("release before start is queued", ear.starting && !inputLines.length);
  started();
  ok("a tap keeps the first recording", inputLines.join("") === "until-quiet\n" && !signals.length && recorder.running);
  readMic("heard  Hello from Ask  "); endMic(0);
  ok("one transcript arrives", sent.length === 1 && sent[0] === "Hello from Ask");
  ear.begin(true); started(); ear.release(false);
  ok("a hold writes once on release", ear.mode === "writing" && inputLines[1] === "stop\n");
  ear.cancel(); readMic("heard late"); endMic(0);
  ok("stop ignores a late transcript", signals[0] === 15 && sent.length === 1 && !ear.mode);
  ear.begin(true); ear.release(true); ear.cancel(); started(); endMic(3);
  ok("Escape during startup withdraws a tap and ignores setup", signals.length === 2 && inputLines.length === 2 && !ear.needsSetup && !ear.problem);
  ear.begin(false); started();
  ok("keyboard activation waits for silence", recorder.command.includes("--until-quiet"));
  endMic(3);
  ok("missing model offers a setup action", ear.needsSetup && ear.problem);
  ear.dismiss();
  ok("dismiss clears a stale microphone warning", !ear.needsSetup && !ear.problem);
  ear.begin(false); started(); readMic("No microphone found"); readMic(""); endMic(1);
  ok("a device error is translated", ear.problem === "local No microphone found" && !ear.needsSetup);
  ear.begin(false); started(); endMic(4);
  ok("silence offers a retry and sends nothing", ear.problem.includes("Nothing heard") && sent.length === 1);

  const speaker = {ear:{...recorder, starting:false}, mode:"", get hearing(){return this.mode === "listening";}, byKey:false, level:0, words:"", detail:"",
    letGo:{restart(){},stop(){}}, keyState:{lastKey:100,letGo:false}, finishingHold:false,
    core:{close(){},search:q=>speaker.query=q}, quiet(){}, Words:{tr:x=>"local "+x}, HandsState:{shown:false}, Hold:{gapMax:700}};
  speaker.companion = speaker;
  bind("Sources/Companion",speaker,["listen","cancel","stop","clear","key"]);
  const callbacks = bind("Sources/Companion",speaker.ear,[]);
  speaker.ear.companion = speaker;
  speaker.ear.Words = speaker.Words;
  const startCore = callbacks(/onStarted:/, []), exitCore = callbacks(/onExited: code => \{$/, ["code"]);
  speaker.listen(true); speaker.stop(); startCore();
  ok("Core release before startup still stops listening", inputLines[2] === "stop\n");
  speaker.cancel(); speaker.ear.running = false; exitCore(3);
  speaker.key(125);
  ok("repeating a cancelled hold does not reopen or send", !speaker.mode && !speaker.query && !speaker.ear.running);
  speaker.listen(true); startCore(); speaker.ear.running = false; exitCore(3); speaker.key(150);
  ok("a missing model opens translated setup only once", speaker.query === "local Set up dictation" && !speaker.ear.running);
  c.mode = "listening"; readCore("note Writing it down…"); readCore("heard  hello  ");
  ok("automatic transcription leaves listening and trims words", c.mode === "writing" && c.detail === "local Writing it down…" && c.ear.heard === "hello");

  const writes = [], done = [];
  const t = {proc:{gen:1,running:true,signal:()=>{},write:v=>writes.push(v)}, generation:1,
    pending:null, live:true, stopped:false, question:null, said:"", note:"", lastLine:"", cards:[],
    code:0, ended:false, declined:false, wrong:false, killer:{stop:()=>{},restart:()=>{}},
    Words:{tr:x=>x}, finished:code=>done.push(code)};
  t.talk = t;
  const end = bind("apps/Ask/Talk", t, ["heard","reply","stop","terminate","finish","launch"])(/onExited:/, ["exitCode"]);
  t.question = {kind:"confirm",deadline:Date.now()-1};
  t.reply("yes");
  ok("expired confirmation cannot reach the next command", !writes.length);
  t.heard("confirm Continue?",1);
  t.reply("yes"); t.reply("yes");
  ok("confirmation is written once", writes.join("") === "yes\n");
  t.pending = ["replacement"];
  t.proc.running = false;
  end(0);
  t.stop();
  later.shift()();
  ok("stop cancels a deferred replacement", !t.proc.running && !t.live && done.length === 1);
  t.live = true; t.stopped = false; t.proc.running = true; t.said = "";
  t.stop();
  t.heard("secret late question",1);
  t.heard("done late result",1);
  ok("output during shutdown is ignored", !t.question && !t.said);
  t.proc.running = false;
  end(0);
  ok("late success cannot replace a stop", t.ended && !t.live && done.length === 2 && done[1] !== 0);
}

// Drive Quick settings with a recording dispatcher. A held key is only one press.
{
  const lines = read("shell/Core/Quick.qml").split("\n");
  const row = after(lines, 0, /id: way$/);
  const ctx = { Qt: { Key_Return: 1, Key_Enter: 2, Key_Space: 3 }, activeFocus: false,
    quick: { armed: "", core: { close() {} } }, get isArmed() { return this.quick.armed === this.modelData.id; },
    sent: [], Quickshell: { execDetached: run => ctx.sent.push(run) } };
  const bindRow = re => new Function("scope", "with (scope) { return " +
      block(lines, after(lines, row, re)).trim().replace(/^\w+(?:\.\w+)?: /, "") + "; }")(ctx);
  ctx.way = { go: bindRow(/^\s*function go\(/) };
  const key = bindRow(/Keys.onPressed:/);
  const blur = new Function("scope", "with (scope) " +
    block(lines, after(lines, row, /onActiveFocusChanged:/)).split("onActiveFocusChanged:")[1]);
  for (const id of ["restart", "firmware", "off", "logout"]) {
    ctx.modelData = { id, asks: true, run: id };
    for (const code of Object.values(ctx.Qt)) {
      ctx.sent = [];
      key({ key: code });
      key({ key: code, isAutoRepeat: true });
      ok(id + " must wait for a second press", ctx.isArmed && !ctx.sent.length);
      blur(ctx);
      key({ key: code });
      ok(id + " disarms when focus leaves", ctx.isArmed && !ctx.sent.length);
      key({ key: code });
      ok(id + " dispatches once", !ctx.isArmed && ctx.sent.length === 1 && ctx.sent[0] === id);
    }
  }
}

if (fails.length) { console.log(fails.map(f => "sources: " + f).join("\n")); process.exit(1); }
