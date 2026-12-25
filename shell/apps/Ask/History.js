.pragma library
// Ask's reading of Intent's transcript (~/.local/state/takumi/intent/transcript.jsonl, docs/intent.md): one JSON
// line per event, grouped by the run's id into conversations. Plain JavaScript, checked by test/routines under
// node. A conversation: {id, at, request, kind (ask or routine), routine, steps: [{n, line, state, status, at}],
// said, stopped, kept: the lines that ran and worked, in order (what takumi routine keep numbers from 1)}.

// The manifest by line: "takumi group name", and "takumi group" for a group's own command.
function index(manifest) {
    var out = {};
    for (var i = 0; i < manifest.length; i++) {
        var c = manifest[i];
        var line = "takumi " + c.group + (c.name === "main" ? "" : " " + c.name);
        // undo: the ABOUT block's undo: lines, a line each (lib/undo.sh, Look/Undo.js reads them); sudo: it asks for a password.
        out[line] = { summary: String(c.summary || "").replace(/\.$/, ""), title: c.title || "", risk: c.risk || 0,
                      undo: String(c.undo || ""), sudo: c.sudo === true };
    }
    return out;
}

function size(map, line) {   // how many of a line's words are its command: 3, 2, or 0 when it is not one
    var w = String(line).split(" ");
    return w.length >= 3 && map[w.slice(0, 3).join(" ")] ? 3 : w.length >= 2 && map[w.slice(0, 2).join(" ")] ? 2 : 0;
}
function find(map, line) { var k = size(map, line); return k ? map[String(line).split(" ").slice(0, k).join(" ")] : null; }
// A line in plain words: the command's summary. Its arguments stay in the line shown under it.
function words(map, line) { var c = find(map, line); return c ? c.summary : ""; }
function risk(map, line) { var c = find(map, line); return c ? c.risk : 0; }
// What its command says about going back (the undo: lines), and how many words come before the line's arguments.
function undo(map, line) { var c = find(map, line); return { label: c ? c.undo : "", from: size(map, line) }; }
function sudo(map, line) { var c = find(map, line); return c ? c.sudo === true : false; }

// Older runs joined the model's proposal and the command's answer in one line.
// Hide only an obsolete approval sentence, keeping other findings and the
// command's own words. The transcript on disk is never rewritten.
function legacyAnswer(text) {
    var pending = /\b(?:(?:once|when|after|if) you (?:approve|confirm)|(?:needs?|pending|awaiting|waiting for|requires?) (?:your )?(?:approval|confirmation)|(?:approve|confirm) (?:it|this|the action) to (?:continue|proceed))\b/i;
    return text.split(/([.!?]+(?:\s+|$))/).reduce(function (out, part, i, all) {
        if (i % 2 || pending.test(part)) return out;
        return out + part + (all[i + 1] || "");
    }, "").trim();
}

function runs(text, keep, map) {
    var byId = Object.create(null), order = [];
    var lines = String(text).split("\n");
    for (var i = 0; i < lines.length; i++) {
        if (!lines[i].trim()) continue;
        var e;
        try { e = JSON.parse(lines[i]); } catch (err) { continue; }
        if (!e || typeof e !== "object" || typeof e.id !== "string" || !e.id || e.id === "--all"
                || e.via === "mcp" || "focus_draft" in e) continue;
        var r = byId[e.id];
        if (!r) {
            r = byId[e.id] = { id: e.id, at: e.at || "", request: "", kind: "ask", routine: "", steps: [], said: "", stopped: "", kept: [] };
            order.push(e.id);
        }
        if (typeof e.request === "string") r.request = e.request;
        if (typeof e.why === "string") r.why = e.why;
        if (e.via === "routine" && typeof e.routine === "string") {
            r.kind = "routine"; r.routine = e.routine; r.request = r.request || r.routine;
        }
        if (typeof e.ran === "string") {
            var ok = e.status === 0;
            // A step asked about before it ran is the same step: its card turns from asked to done.
            var at = -1;
            for (var j = r.steps.length - 1; j >= 0; j--) if (r.steps[j].line === e.ran && r.steps[j].state === "approved") { at = j; break; }
            // Its number (what the answer cites as [n]) and when it ran, read back for the answer's sources.
            // undo: the takumi line that puts it back, "hand", "never" or "nothing" (lib/undo.sh), stays: what does not come
            // back, what the person does or what is gone; approved: it was asked about first.
            var step = { n: e.step || 0, line: e.ran, state: ok ? "done" : e.interrupted ? "interrupted" : "failed", status: e.status, at: e.at ? Date.parse(e.at) / 1000 : 0,
                         undo: typeof e.undo === "string" ? e.undo : "", stays: typeof e.stays === "string" ? e.stays : "", approved: e.approved === true, undone: false };
            if (at >= 0) r.steps[at] = step; else r.steps.push(step);
            if (ok) r.kept.push(e.ran);
            else if (e.approved) r.batchFailed = true;
        } else if (typeof e.undone === "string") {
            // takumi intent undo put a change back: the newest step with that line that is not put back yet.
            if (e.status === 0) for (var u = r.steps.length - 1; u >= 0; u--) if (r.steps[u].line === e.undone && !r.steps[u].undone) { r.steps[u].undone = true; break; }
        } else if (typeof e.skipped === "string") {
            r.steps.push({ n: 0, line: e.skipped, state: "skipped", status: null });
        } else if (e.asked !== undefined) {
            if (typeof e.approved === "boolean") r.decided = true;
            var asked = Array.isArray(e.asked) ? e.asked : [e.asked];
            for (var k = 0; k < asked.length; k++) {
                var state = e.waiting ? "waiting" : e.approved === false ? "skipped" : "approved";
                r.steps.push({ n: 0, line: String(asked[k]), state: state, status: null });
            }
        }
        var legacy = r.kind === "ask" && r.decided && !e.outcome;
        if (typeof e.said === "string") r.said = legacy ? legacyAnswer(e.said) : e.said;
        if (typeof e.stopped === "string") r.stopped = legacy ? legacyAnswer(e.stopped) : e.stopped;
    }
    // An orphaned answer or a record from another app must not displace a conversation.
    order = order.filter(function (id) { return byId[id].request || byId[id].steps.length; });
    var out = [];
    for (var m = Math.max(0, order.length - keep); m < order.length; m++) {
        var run = byId[order[m]];
        for (var s = 0; s < run.steps.length; s++) {
            var st = run.steps[s], c = map ? find(map, st.line) : null;
            st.n = s + 1;
            if (c) { st.title = c.title; st.summary = c.summary; st.risk = c.risk; }
            // The Core approves a batch at once, but stops on the first error.
            if (run.batchFailed && st.state === "approved") st.state = "skipped";
        }
        // What it changed (takumi intent undo's rule): a step that worked and was approved, or says how it goes back,
        // unless it says there is nothing to put back.
        run.changes = run.steps.filter(function (x) { return x.state === "done" && (x.approved || x.undo) && x.undo !== "nothing"; });
        run.left = run.changes.filter(function (x) { return x.undo.indexOf("takumi ") === 0 && !x.undone; }).length;
        run.title = title(run.request);
        out.push(run);
    }
    return out;
}

// A day in words, for a time in a conversation or a routine: Today, Yesterday, or the weekday and date.
function day(d, now) {
    var a = new Date(d.getFullYear(), d.getMonth(), d.getDate()), b = new Date(now.getFullYear(), now.getMonth(), now.getDate());
    var diff = Math.round((b - a) / 86400000);
    if (diff === 0) return "Today";
    if (diff === 1) return "Yesterday";
    if (diff === -1) return "Tomorrow";
    var days = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"], months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];
    return days[d.getDay()] + " " + d.getDate() + " " + months[d.getMonth()];
}
// "2026-12-08 07:30", as takumi routine list writes a time, as a Date in local time.
function local(s) {
    var m = String(s || "").match(/^(\d{4})-(\d{2})-(\d{2})[ T](\d{2}):(\d{2})/);
    return m ? new Date(Number(m[1]), Number(m[2]) - 1, Number(m[3]), Number(m[4]), Number(m[5])) : null;
}

// A conversation's title from what was asked: its first sentence, without "please" or "can you", at most about
// six words, capitalised. "How much space is free, and which network am I on?" → "How much space is free".
function title(request) {
    var t = String(request || "").replace(/\s+/g, " ").trim();
    t = t.replace(/^(hey|hi|ok|okay)[,!]?\s+/i, "").replace(/^(please|pls)\s+/i, "")
         .replace(/^(can|could|would|will) you( please)?\s+/i, "").replace(/^i (want|need|would like) (you )?to\s+/i, "");
    t = t.split(/[.?!;:]\s|[.?!]$|,\s+(and|then|also)\s+|\s+and then\s+|\s+—\s+/i)[0] || t;
    var w = t.split(" ");
    if (w.length > 7) t = w.slice(0, 6).join(" ") + "…";
    t = t.replace(/[,.;:]+$/, "");
    return t ? t.charAt(0).toUpperCase() + t.slice(1) : "";
}

// A time of day as people type it, as "HH:MM": "7:30", "0730", "7.30", "7:30 pm" and "7pm" are read; anything else
// is "".
function time(text) {
    var m = String(text || "").trim().match(/^(\d{1,2})(?:[:.]?(\d{2}))?\s*(?:([ap])\.?m\.?)?$/i);
    if (!m || (!m[2] && !m[3])) return "";
    var h = Number(m[1]), mi = Number(m[2] || 0);
    if (m[3]) {
        if (h < 1 || h > 12) return "";
        h = h % 12 + (m[3].toLowerCase() === "p" ? 12 : 0);
    }
    if (h > 23 || mi > 59) return "";
    return (h < 10 ? "0" : "") + h + ":" + (mi < 10 ? "0" : "") + mi;
}

if (typeof module !== "undefined") module.exports = { index: index, words: words, risk: risk, undo: undo, sudo: sudo, runs: runs, day: day, local: local, title: title, time: time };
