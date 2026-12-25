pragma Singleton
// Hands, as the shell sees it (docs/hands.md, "How it works"). The engine (lib/hands/engine.py) and the shell
// talk through $XDG_RUNTIME_DIR/takumi/hands/; this reads what the engine writes and writes what the shell says:
//
//   state.json  read: what it is doing, for whom, in your own words, and what it did so far
//   draw.json   read: what is drawn at the things themselves ({"rev", "items", "map"}: Hands/Overlay.qml, Hands/Drawing.qml)
//   ask.json    read: a question waiting on you (Core/HandsFace.qml; its turn is kept by Sources/Approvals.qml, kind "hands")
//   pid         watched: the engine keeps it locked for as long as it lives, so its end is known the moment it comes
//   answer      written: "<id> yes", "<id> no" or "<id> 2" (an option), one line, replaced
//   inbox       written: your words, "typed\t<words>", and what a button says, "control\t<go|wait|clear|stop>"
//   touched     written: when the computer came to life or to rest, and when the Core took the keys
//
// Every file is watched (FileView), never polled: the engine writes each one whole and renames it into place.
// One instance for the whole shell; the Core, the Palette and the overlay on every screen read it.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../Look"

Singleton {
    id: hands

    readonly property string dir: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/takumi/hands"

    // --- What it is doing (state.json).
    property bool on: false
    property string mode: ""               // listening, working, paused, waiting, stopping
    property string phase: ""              // while it works: look, think or act
    property string step: ""               // what it is doing now ("Pressing Bold")
    property string task: ""               // the whole of it, in two to four words
    property string asked: ""              // what you asked, as you said it
    property var parts: []                 // the same in its parts, once Hands knows them
    property int at: 0                     // the part it is on; as many as there are once all of it is done
    property string words: ""              // what it said last
    property string app: ""                // the program in front, and its id
    property string appId: ""
    property string output: ""             // the screen it works on
    property string engine: ""
    property string session: ""
    property bool wrong: false             // what it said last is something to know (it could not go on), and stays on show
    property bool teaching: false          // it shows a step and you do it
    property string looks: ""              // who is shown the screen now, where the screen itself had no room to say so
    property string coming: ""             // the act that is shown, or was when you took the computer, in words
    property var seen: ({})                // the pictures that left the computer: {n, at, of, to}
    property var tally: ({})               // what this task did: {n, back, final}
    property var did: []                   // its last acts: [{t, words, undo, final}]
    readonly property string provider: ({claude: "Claude Code", codex: "Codex", anthropic: "Anthropic", openai: "OpenAI"})[engine] ?? engine
    readonly property bool paused: on && mode === "paused"
    readonly property bool working: on && mode === "working"
    // Something is under way, or waits for you: the Core shows your words and the line (Core/HandsFace.qml). Otherwise
    // Hands is only on, and a mark at rest says so.
    readonly property bool busy: shown && (working || paused || teaching || asking || mode === "waiting")
    // What it is doing in one line, for the mark of a Core that is away, a tooltip and a screen reader.
    readonly property string brief: !shown ? "" : asking ? String(ask.question ?? "") : paused ? Words.tr("You have the computer")
        : working || teaching ? step || task || Words.tr("Hands") : listens ? Words.tr("Hands · listening") : Words.tr("Hands")
    // The act it is about to do or is doing on a screen (draw.json's "next").
    function next(screen) { return items.find(i => i.id === "next" && (screen === "" || !i.output || i.output === screen)) ?? null; }
    // Where your words under way stand on each screen: {<output>: {x0, x1, y, edge, card}}, for the line to begin at; card, the box
    // of the Core while it is higher than its row: nothing is drawn over that. The Core
    // says so; none while they are not to be seen.
    property var places: ({})
    function placed(screen, where) {
        if (same(places[screen] ?? null, where)) return;
        const p = Object.assign({}, places);
        if (where) p[screen] = where; else delete p[screen];
        places = p;
    }

    function same(a, b) { return JSON.stringify(a) === JSON.stringify(b); }
    function readState(text) {
        let s = {};
        try { s = JSON.parse(text) ?? {}; } catch (e) { s = {}; }
        const now = s.on === true;
        const next = now ? String(s.session ?? "") : "";
        if (next !== session) {
            answeredId = "";
            if (session) { items = []; rev = -1; ask = null; }
        }
        session = next;
        engine = String(s.engine ?? "");
        // A list is replaced only when it changed, so what is on show for it stays.
        const lists = { parts: s.parts, did: s.did };
        for (const k in lists) { const v = now && Array.isArray(lists[k]) ? lists[k] : []; if (!same(v, hands[k])) hands[k] = v; }
        for (const k of ["seen", "tally"]) { const v = now && s[k] ? s[k] : {}; if (!same(v, hands[k])) hands[k] = v; }
        at = now ? Number(s.at ?? 0) : 0;
        for (const k of ["phase", "step", "task", "asked", "words", "app", "output", "looks", "coming"]) hands[k] = now ? String(s[k] ?? "") : "";
        appId = now ? String(s.app_id ?? "") : "";
        wrong = now && s.wrong === true;
        teaching = now && s.teaching === true;
        mode = now ? String(s.mode ?? "listening") : "";
        on = now;
        if (now) { if (!alive || life.session !== session) follow(); }
        else { items = []; rev = -1; ask = null; }
    }

    // A state.json left by an engine that is gone (it was killed outright, so it could not say "off") does not keep
    // the Core saying Hands is on: the engine holds a lock on its pid file for as long as it lives, and the wait for
    // that lock ends when it does.
    property bool alive: false
    readonly property bool shown: on && alive
    function follow() { if (!life.running) { life.session = session; life.running = true; } }
    property Process life: Process {
        property string session: ""        // whose end it waits for
        command: ["sh", "-c", 'f="$1/pid"; [ -s "$f" ] || exit 1; flock -sn "$f" true && exit 1; echo held; exec flock -s "$f" true', "sh", hands.dir]
        stdout: SplitParser { onRead: hands.alive = true }
        onExited: {
            hands.alive = false;
            if (hands.on && hands.session !== session) hands.follow();   // another one began meanwhile
            else { hands.items = []; hands.ask = null; }
        }
    }

    // --- What it draws (draw.json): the items as the engine wrote them, every output's, and where something is on the
    // screen it works on (Line.js busy), for the line to go round.
    property var items: []
    property var map: null
    property int rev: -1
    function readDraw(text) {
        let d = null;
        try { d = JSON.parse(text); } catch (e) { return; }   // half a file cannot happen (rename), but a bad one keeps the last
        const r = Number(d?.rev ?? 0);
        if (r === rev) return;
        rev = r;
        if (!same(map, d?.map ?? null)) map = d?.map ?? null;
        items = Array.isArray(d?.items) ? d.items.filter(i => i && typeof i === "object" && i.id !== undefined) : [];
    }

    // --- A question (ask.json): {"id", "kind", "question", "detail", "countdown", "yes", "no", …}. Once answered here
    // it is put away at once, even while the engine has not yet taken the file back.
    property var ask: null
    property string answeredId: ""
    readonly property bool asking: shown && ask !== null && String(ask.id ?? "") !== "" && String(ask.id) !== answeredId
    function readAsk(text) {
        let a = null;
        try { a = JSON.parse(text); } catch (e) { a = null; }
        ask = a && a.question ? a : null;
    }
    // true is yes, false is no, a number one of the question's options (from 1). Written whole and renamed into place,
    // the id as an argument, never in the script.
    function answer(value) {
        if (!asking) return;
        const id = String(ask.id);
        answeredId = id;
        Quickshell.execDetached(["sh", "-c", 'printf "%s %s\\n" "$2" "$3" > "$1/answer.tmp" && mv -f "$1/answer.tmp" "$1/answer"',
                                 "sh", dir, id, value === true ? "yes" : value === false ? "no" : String(Math.round(value))]);
    }

    // --- What you say. One small process writes all of it for as long as Hands is on, so a touch or a button costs no
    // start of a program: a line "t…" goes to touched, a line "i…" to the inbox.
    property Process pen: Process {
        stdinEnabled: true
        command: ["sh", "-c", 'cd "$1" || exit 1; while IFS= read -r l; do case "$l" in t*) printf "%s\\n" "${l#t}" >> touched ;; i*) printf "%s\\n" "${l#i}" >> inbox ;; esac; done', "sh", hands.dir]
        onStarted: hands.tellSeat("-")     // it starts to look now, and cannot know yet whether you are at it
    }
    onShownChanged: pen.running = shown
    function note(line) { if (pen.running) pen.write(line + "\n"); }
    // What you typed or said to it. What it understands by itself (stop, wait, go on, next step, yes, no) it does at
    // once, in any of Takumi's languages (lib/hands/said.py); the rest is its engine's to read.
    signal told(string words)
    function tell(text, how) {
        const line = String(text).replace(/\s+/g, " ").trim();
        if (!line) return;
        note("i" + (how || "typed") + "\t" + line);
        told(line);
    }
    // What a button says: go, wait, clear or stop.
    function control(word) { note("icontrol\t" + word); }
    function start() { Quickshell.execDetached(["takumi", "hands", "start"]); }
    function stop() { control("stop"); Quickshell.execDetached(["takumi", "hands", "stop"]); }
    // Words for Hands from the Palette and from held speech, as the command that takes them there: how it listens is a
    // setting, everything else is told to Hands.
    function action(text, source) {
        const request = String(text).trim();
        const key = request.toLowerCase().replace(/[.!?]+$/, "").trim();
        if (["hold to talk", "stop listening"].includes(key))
            return { title: Words.tr("Hold to talk"), icon: "mic", run: ["takumi", "hands", "listen", "held"] };
        if (source === "typed" && key === "talk freely")
            return { title: Words.tr("Talk freely"), icon: "mic", run: ["takumi", "hands", "listen", "free"] };
        const stops = ["stop", "stop hands", "hands stop"].includes(key);
        return { title: stops ? Words.tr("Stop Hands") : "", icon: stops ? "stop" : "pointer",
                 run: stops ? ["takumi", "hands", "stop"] : ["takumi", "hands", "tell", "--session", session, "--from", source, "--", request] };
    }

    // --- You first. niri says when the seat comes to life and when it rests (an idle monitor of a quarter of a second,
    // apps' inhibitors ignored); each goes to `touched` with its time, and the engine, which knows its own acts to the
    // millisecond, tells your hand from its own. While the Core has the keys (the Palette, a question, talking) you are
    // talking to Takumi, not taking over: the engine presses and types nothing until the Core lets go.
    property bool coreBusy: false          // shell.qml binds it
    onCoreBusyChanged: tellSeat(coreBusy ? "core" : idle.isIdle ? "0" : "-")
    property IdleMonitor idle: IdleMonitor {
        enabled: hands.shown
        timeout: 0.25
        respectInhibitors: false
        onIsIdleChanged: if (!hands.coreBusy) hands.tellSeat(isIdle ? "0" : "1")
    }
    function tellSeat(what) { note("t" + Date.now() + " " + what); }

    // --- Its settings (~/.config/takumi/hands.toml): its pace (takumi hands pace), of which "fastest" shows as a small mark
    // in the Core; whether it hears you the whole time (takumi hands listen); and how much its engine is shown (takumi
    // hands sees): the screen, the window in front, or names only.
    property bool fastest: false
    property bool listens: false
    property string sees: "screen"
    function show(much) { sees = much; Quickshell.execDetached(["takumi", "hands", "sees", much]); }
    function readSettings(text) {
        fastest = /^pace\s*=\s*"fastest"/m.test(text);
        listens = /^listen\s*=\s*"free"/m.test(text);
        sees = /^sees\s*=\s*"(screen|window|names)"/m.exec(text)?.[1] ?? "screen";
    }
    property FileView settings: FileView {
        path: Quickshell.env("HOME") + "/.config/takumi/hands.toml"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: hands.readSettings(text())
        onLoadFailed: hands.readSettings("")
    }

    // --- The files. The folder is made first, so each file can be watched before the engine first writes it.
    property bool ready: false
    property Process maker: Process {
        running: true
        command: ["mkdir", "-p", hands.dir]
        onExited: hands.ready = true
    }
    property FileView stateFile: FileView {
        path: hands.ready ? hands.dir + "/state.json" : ""
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: hands.readState(text())
        onLoadFailed: hands.readState("{}")
    }
    property FileView drawFile: FileView {
        path: hands.ready ? hands.dir + "/draw.json" : ""
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: hands.readDraw(text())
        onLoadFailed: { hands.items = []; hands.rev = -1; }
    }
    property FileView askFile: FileView {
        path: hands.ready ? hands.dir + "/ask.json" : ""
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: hands.readAsk(text())
        onLoadFailed: hands.ask = null
    }
}
