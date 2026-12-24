.pragma library
// The order Notes does things in, in plain JavaScript so test/notes runs the same code under node. The window
// asks one command at a time: what is typed is kept, a note is left, another is opened, the window closes. Each
// is a job in a line, and a job is given the note it is about, not that note's name, because keeping a note may
// rename it while later jobs wait. Nothing here reads or writes a file: next() says which takumi notes command
// to run and what to write to its input, done() reads its answer.
//
// Nothing typed is lost on the way: another note is opened, or the window closed, only after what was typed
// is kept. If that fails, the jobs behind it are dropped and the text stays in the window. A note whose file
// changed underneath is asked about while it is open, and kept as a new note beside the file when it is left.

// In one pane, show saved notes first. A draft already being typed stays in view on resize.
function startInEditor(ready, total, draft) {
    return draft || (ready && total === 0);
}

// The requested search, visible field and result must agree, including when the field is cleared.
function searching(ready, paused, text, query, listedQuery) {
    return !ready || paused || query !== text.trim() || listedQuery !== query;
}
// Section labels are rows too, so a note's index in the store is not its position on screen.
function rowIndex(listed, id) { return listed.findIndex(r => r.note !== null && r.note.id === id); }

// Keep only coordinates, scoped to the file version read or saved in this window.
function remember(positions, id, seen, position) {
    if (!id || !seen) return positions;
    const recent = positions.filter(p => p.id !== id).slice(-31);
    recent.push({ id: id, seen: seen, position: position });
    return recent;
}
function positionFor(positions, doc) {
    const mark = positions.find(p => p.id === doc.id && p.seen === doc.seen);
    return mark ? mark.position : null;
}

function blank(text) { return !/\S/.test(text || ""); }

// A note on the desk: the name its file has ("" until it is first kept), the mark of that file as it was read
// or written, the text as last read or kept, and whether keeping it was refused because the file had changed.
function sheet() { return { id: "", seen: "", kept: "", clash: false, title: "", words: 0, pinned: false }; }
function make() { return { doc: sheet(), jobs: [], busy: null, lost: null }; }

function ours(job, doc) { return job !== null && job !== undefined && job.what === "save" && job.doc === doc; }
// Another note, a new one or the window's end is on its way: until it comes, the text on show is not typed into.
function moving(desk) {
    const away = j => j !== null && (j.what === "show" || j.what === "fresh" || j.what === "quit");
    return away(desk.busy) || desk.jobs.some(away);
}
// The open note is being kept, or waits to be.
function keeping(desk) { return ours(desk.busy, desk.doc) || desk.jobs.some(j => ours(j, desk.doc)); }

// keep: what the window holds of the open note is kept, unless it is as kept already, is nothing at all, or the
// file changed underneath and the person has not said whose to keep (mine says: mine). True when a job was
// queued or one already under way is keeping this very text.
function keep(desk, text, mine) {
    const doc = desk.doc;
    if (blank(text)) return false;
    if (!mine && doc.clash) return false;
    // An undo can arrive while an older edit is on its way to disk. Coalesce
    // with the queued edit before comparing against either previous snapshot.
    const last = desk.jobs[desk.jobs.length - 1];
    if (ours(last, doc)) { last.text = text; last.mine = last.mine || mine === true; return true; }
    if (!mine && !desk.jobs.some(j => ours(j, doc))) {
        if (ours(desk.busy, doc)) {
            if (desk.busy.text === text) return true;
        } else if (text === doc.kept) return false;
    }
    desk.jobs.push({ what: "save", doc: doc, text: text, mine: mine === true, away: false });
    return true;
}

// leave: the open note is being left with this text in the window. Emptied, it is taken out (to the Trash) if
// it was ever kept with something in it. Changed underneath and never settled, the window's text is kept as a
// new note beside the file. Otherwise it is kept as any typing is, and marked as left.
function leave(desk, text) {
    const doc = desk.doc;
    if (blank(text)) {
        desk.jobs = desk.jobs.filter(j => !ours(j, doc));
        if (!doc.clash) desk.jobs.push({ what: "remove", doc: doc, quiet: true });
        return;
    }
    if (doc.clash) {
        if (text !== doc.kept) desk.jobs.push({ what: "save", doc: sheet(), text: text, mine: false, away: true, beside: true });
        return;
    }
    if (!keep(desk, text, false)) return;
    const last = desk.jobs[desk.jobs.length - 1];
    if (ours(last, doc)) last.away = true; else if (ours(desk.busy, doc)) desk.busy.away = true;
}

// go: to another note. Asked again before the first has come (the arrows held down), only the last one is opened.
function go(desk, id, text) {
    if (!moving(desk)) {
        if (id === desk.doc.id) return;
        leave(desk, text);
    }
    for (let i = desk.jobs.length - 1; i >= 0; i--) if (desk.jobs[i].what === "show") { desk.jobs[i].id = id; return; }
    desk.jobs.push({ what: "show", id: id });
}
// again: the open note as its file is now, in place of what the window holds ("Take the file's").
function again(desk) { if (desk.doc.id !== "") desk.jobs.push({ what: "show", id: desk.doc.id }); }
// fresh: to a new, empty note.
function fresh(desk, text) {
    if (!moving(desk)) leave(desk, text);
    if (!desk.jobs.some(j => j.what === "fresh")) desk.jobs.push({ what: "fresh" });
}
// quit: the window closes once what is typed is kept. Text that could not be kept the last time is not tried
// again: the person was told, and closing a second time leaves without it.
function quit(desk, text) {
    if (desk.lost !== null && desk.lost === text) { desk.jobs = [{ what: "quit" }]; return; }
    if (!moving(desk)) leave(desk, text);
    if (!desk.jobs.some(j => j.what === "quit")) desk.jobs.push({ what: "quit" });
}
// takeOut: the open note goes to the Trash, whatever was typed since, and a new one takes its place.
function takeOut(desk) {
    const doc = desk.doc;
    desk.jobs = desk.jobs.filter(j => !ours(j, doc));
    desk.jobs.push({ what: "remove", doc: doc, quiet: false }, { what: "fresh" });
}
function pin(desk, on) { desk.jobs.push({ what: "pin", doc: desk.doc, on: on === true }); }
function files(desk) { desk.jobs.push({ what: "files", doc: desk.doc }); }

// next: the next job that has something to do. { job, argv, input } to run a command and write to its input,
// { job, event } for one that needs no command, null when the line is empty. A job that has become needless
// (the text is as kept, the note has no file) is passed over.
function next(desk) {
    while (desk.jobs.length > 0) {
        const job = desk.jobs.shift(), doc = job.doc;
        if (job.what === "save") {
            if (blank(job.text) || (!job.mine && job.text === doc.kept)) continue;
            desk.busy = job;
            return { job: job, argv: ["takumi", "notes", "save", "--json"],
                     input: JSON.stringify({ id: doc.id, text: job.text, seen: doc.seen, mine: job.mine === true }) + "\n" };
        }
        if (job.what === "remove") {
            if (doc.id === "" || (job.quiet && blank(doc.kept))) continue;
            desk.busy = job;
            return { job: job, argv: ["takumi", "notes", "remove", doc.id, "--seen", doc.seen], input: "" };
        }
        if (job.what === "show") { desk.busy = job; return { job: job, argv: ["takumi", "notes", "show", job.id], input: "" }; }
        if (job.what === "pin") {
            if (doc.id === "") continue;
            desk.busy = job;
            return { job: job, argv: ["takumi", "notes", "pin", doc.id, job.on ? "on" : "off"], input: "" };
        }
        if (job.what === "files") {
            if (doc.id === "") continue;
            desk.busy = job;
            return { job: job, argv: ["takumi", "notes", "files", doc.id], input: "" };
        }
        if (job.what === "fresh") { desk.doc = sheet(); return { job: job, event: { what: "fresh", ok: true, code: 0, text: "", said: "" } }; }
        if (job.what === "quit") return { job: job, event: { what: "quit", ok: true, code: 0, text: "", said: "" } };
    }
    return null;
}

// done: the command of the job under way has ended with this status, having printed this. Says what came of
// it: { what, ok, code, said, text (a note's, when one was opened), open (it was about the note on the desk),
// beside (the text was kept as a new note beside a changed file), quiet }.
function done(desk, code, out, err) {
    const job = desk.busy;
    desk.busy = null;
    const last = t => String(t || "").split("\n").filter(s => s.trim() !== "").pop() || "";
    let v = null;
    try { v = JSON.parse(last(out)); } catch (e) { v = null; }
    const answered = v !== null && typeof v === "object";
    const ev = { what: job.what, ok: code === 0, code: code, said: "", text: "", open: job.doc === desk.doc, beside: false, quiet: job.quiet === true };
    if (job.what === "save") {
        const doc = job.doc;
        ev.ok = code === 0 && answered && typeof v.id === "string" && v.id !== "";
        if (ev.ok) {
            doc.id = v.id; doc.seen = v.seen || ""; doc.kept = job.text; doc.clash = false;
            doc.title = v.title || ""; doc.words = v.words || 0; doc.pinned = v.pinned === true;
            ev.beside = job.beside === true;
            desk.lost = null;
        } else if (code === 7 && job.away) {
            // Left already: the window's text becomes a new note beside the file that changed, before anything else.
            desk.jobs.unshift({ what: "save", doc: sheet(), text: job.text, mine: false, away: true, beside: true });
        } else if (code === 7) {
            doc.clash = true;
        } else {
            desk.jobs = [];
            desk.lost = job.text;
            ev.said = (answered && v.said) || last(err);
        }
    } else if (job.what === "show") {
        ev.ok = code === 0 && answered && v.id === job.id && typeof v.text === "string" && typeof v.seen === "string" && v.seen !== "";
        if (ev.ok) {
            desk.doc = Object.assign(sheet(), { id: v.id, seen: v.seen || "", kept: v.text, title: v.title || "", words: v.words || 0, pinned: v.pinned === true });
            ev.text = v.text; ev.open = true;
            desk.lost = null;
        } else {
            ev.said = last(err);
        }
    } else if (job.what === "remove") {
        if (ev.ok) Object.assign(job.doc, sheet());
        else if (!job.quiet) desk.jobs = [];
        ev.said = ev.ok ? last(out) : last(err);
    } else if (job.what === "pin") {
        if (ev.ok) job.doc.pinned = job.on;
        ev.said = ev.ok ? last(out) : last(err);
    } else {
        ev.said = ev.ok ? last(out) : last(err);
    }
    return ev;
}
