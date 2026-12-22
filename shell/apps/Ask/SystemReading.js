.pragma library
// Readings of the system beneath the desktop, for Ask (Reading.qml): a step that ran `takumi system` or `takumi
// system service <name>` is read again as JSON (risk 0) and drawn as a Computer Health area is drawn: its name, its
// word, its sentence, its figures and what can be done. A service's verbs (Restart, Stop, Start, starting by
// itself) run through `takumi intent run --pressed`: the press is the person's approval, and the run is kept with
// the line that puts it back (docs/system.md). Plain JavaScript, checked by test/routines under node.

// The JSON reader for a step's line, or null when it is not a system reading: ["takumi", "system", …, "--json"].
function command(line) {
    var w = String(line || "").trim().split(/\s+/);
    if (w[0] !== "takumi" || w[1] !== "system") return null;
    if (w.length === 2 || (w.length === 3 && w[2] === "main")) return ["takumi", "system", "--json"];
    if (w[2] === "service" && /^[A-Za-z0-9][A-Za-z0-9@._:\\-]*$/.test(w[3] || "")) {
        var argv = ["takumi", "system", "service", w[3]];
        if (w[4] === "--user" || w[4] === "--system") argv.push(w[4]);
        return argv.concat(["--json"]);
    }
    return null;
}

function fill(text, args) {
    return String(text).replace(/\{([a-z_]+)\}/g, function (m, k) { return args && args[k] !== undefined ? String(args[k]) : m; });
}

// A verb the person presses: what it says, its glyph, and the takumi line, kept as approved when it runs.
function verb(text, glyph, said, words) {
    return { text: text, glyph: glyph, run: ["takumi", "intent", "run", "--pressed", "--said", said].concat(words), talk: true };
}

function uptime(s, tr) {
    var d = Math.floor(s / 86400), h = Math.floor(s % 86400 / 3600), m = Math.floor(s % 3600 / 60);
    if (d > 0) return tr("{d} d {h} h", { d: d, h: h });
    if (h > 0) return tr("{h} h {m} min", { h: h, m: m });
    return tr("{m} min", { m: m });
}

// systemd's time ("2026-12-14 09:12:01 UTC", in this computer's zone) as a whole phrase for a sentence, the way
// the rest of Ask says a time: "since 09:12", "since yesterday at 09:12", "since 2 Jan at 09:12" (how: "since"),
// or "at 09:12", "yesterday at 09:12", "on 2 Jan at 09:12" (how: "at").
function when(s, how, now, tr) {
    tr = tr || fill;
    var m = /^(\d{4})-(\d{2})-(\d{2}) (\d{2}:\d{2})/.exec(String(s || ""));
    if (!m) return String(s || "");
    var d = now || new Date();
    var day = new Date(+m[1], +m[2] - 1, +m[3]), today = new Date(d.getFullYear(), d.getMonth(), d.getDate());
    var ago = Math.round((today - day) / 86400000), a = { time: m[4], date: m[1] + "-" + m[2] + "-" + m[3] };
    if (how === "since") return ago === 0 ? tr("since {time}", a) : ago === 1 ? tr("since yesterday at {time}", a) : tr("since {date} at {time}", a);
    return ago === 0 ? tr("at {time}", a) : ago === 1 ? tr("yesterday at {time}", a) : tr("on {date} at {time}", a);
}

// A figure with its decimals; the window hands in the shell's own (Words.figure), which knows how the language writes it.
function plain(v, places) { return places === undefined ? String(v) : Number(v).toFixed(places); }
function mb(bytes, tr, figure) { return bytes >= 1073741824 ? [figure(bytes / 1073741824, 1), tr("GB")] : [figure(Math.round(bytes / 1048576 * 10) / 10), tr("MB")]; }

// The whole system, from `takumi system --json`.
function system(v, tr, figure) {
    var failed = v.failed || [];
    var used = v.memory && v.memory.total > 0 ? v.memory.total - v.memory.available : -1;
    var line = tr("Running for {time}", { time: uptime(v.up || 0, tr) });
    if ((v.marks || []).length) line += ". " + tr("The kernel is marked: {why}", { why: v.marks.join(", ") });
    // What failed is said on a line of its own, in red; the rest stays dim, since it is not the failure.
    var alert = failed.length === 1 ? tr("Stopped by a failure: {name}", { name: failed[0].unit.replace(/\.service$/, "") })
        : failed.length > 1 ? tr("{n} services stopped by a failure", { n: failed.length }) : "";
    var figures = [{ label: tr("Load, {n} cores", { n: v.cores || 1 }), value: figure((v.load || [0])[0], 2), unit: "" }];
    if (used >= 0) figures.push({ label: tr("In use of {n} GB", { n: figure(v.memory.total / 1048576, 1) }), value: figure(used / 1048576, 1), unit: tr("GB") });
    figures.push({ label: tr("Errors this boot"), value: String(v.errors || 0), unit: "" });
    var verbs = failed.slice(0, 2).map(function (f) {
        return verb(tr("Restart {name}", { name: f.unit.replace(/\.service$/, "") }), "restart", tr("Restart {name}", { name: f.unit }),
            ["system", "restart", f.unit, "--" + f.scope]);
    });
    if ((v.errors || 0) > 0) verbs.push(verb(tr("Errors this boot"), "doc", tr("Errors this boot"), ["system", "logs", "--errors"]));
    return [{
        id: "system", title: "System", glyph: "chip", status: failed.length ? "failed" : "ok", loud: "line",
        word: "Linux " + (v.kernel || ""), alert: alert, line: line, figures: figures, verbs: verbs
    }];
}

// One service, from `takumi system service <name> --json`.
function service(v, tr, figure) {
    var scope = "--" + (v.scope || "system"), u = v.unit || "";
    var word = v.state === "failed" ? tr("failed") : v.state === "active" ? (v.sub === "running" ? tr("running") : tr("on"))
        : v.state === "activating" ? tr("starting") : tr("off");
    var starts = v.starts === "enabled" ? tr("It starts by itself") : v.starts === "disabled" ? tr("It starts only when asked")
        : v.starts === "masked" ? tr("Masked: nothing can start it") : tr("Something else starts it when needed");
    var line;
    if (v.state === "active") line = tr("Running {since}", { since: when(v.since, "since", null, tr) }) + (v.pid > 0 ? ", " + tr("process {n}", { n: v.pid }) : "") + ". " + starts;
    else if (v.state === "failed") {
        // systemd's result in words; the service's own last line says the rest. What starts it waits for later.
        var at = { when: when(v.since, "at", null, tr) };
        line = v.result === "signal" || v.result === "core-dump" ? tr("Crashed {when}", at)
            : v.result === "timeout" ? tr("Took too long and was stopped {when}", at)
            : v.result === "oom-kill" ? tr("Ran out of memory {when}", at)
            : tr("Stopped by a failure {when}", at);
        var last = (v.lines || []).length ? v.lines[v.lines.length - 1].message : "";
        if (last) line += " — " + last;
    }
    else line = starts;
    var figures = [];
    if (v.memory !== null && v.memory !== undefined && v.state === "active") { var m = mb(v.memory, tr, figure); figures.push({ label: tr("Memory"), value: m[0], unit: m[1] }); }
    if (v.restarts > 0) figures.push({ label: tr("Restarts"), value: String(v.restarts), unit: "" });
    var verbs = [];
    function act(text, said, glyph, what) { verbs.push(verb(tr(text), glyph, tr(said, { name: u }), ["system", what, u, scope])); }
    if (v.state === "active") { act("Restart", "Restart {name}", "restart", "restart"); act("Stop", "Stop {name}", "stop", "stop"); }
    else if (v.state === "failed") act("Restart", "Restart {name}", "restart", "restart");
    else if (v.starts !== "masked") act("Start", "Start {name}", "play", "start");
    if (v.starts === "enabled") act("Stop starting by itself", "Stop {name} starting by itself", "power", "disable");
    else if (v.starts === "disabled") act("Start by itself", "Start {name} by itself", "power", "enable");
    return [{
        id: "service", title: v.description || u, glyph: "pulse", status: v.state === "failed" ? "failed" : "ok",
        word: word, line: line, figures: figures, verbs: verbs.slice(0, 3)
    }];
}

// The areas a reading draws from what its reader printed; tr(text, args) says a sentence in the person's language, and
// figure(number, places) writes a number as it does.
function areas(line, text, tr, figure) {
    tr = tr || fill;
    figure = figure || plain;
    var v;
    try { v = JSON.parse(text); } catch (e) { return []; }
    var argv = command(line);
    if (!argv || !v || typeof v !== "object") return [];
    return argv[2] === "service" ? service(v, tr, figure) : system(v, tr, figure);
}

if (typeof module !== "undefined") module.exports = { command: command, areas: areas, when: when };
