pragma Singleton
// Hands, as the shell sees it (docs/hands.md, "How it works"). The engine (lib/hands/engine.py) and the shell
// talk through $XDG_RUNTIME_DIR/takumi/hands/; this reads what the engine writes and writes what the shell says:
//
//   state.json  read: on, mode (listening, working, paused, waiting, stopping), step, engine, since
//   draw.json   read: what the overlay draws ({"rev", "items"}: Hands/Overlay.qml, Hands/Drawing.qml)
//   ask.json    read: a question waiting on you (the Core asks it: Sources/Approvals.qml, kind "hands")
//   answer      written: "<id> yes" or "<id> no", one line, replaced
//   touched     written: a line, the time in ms, each time you took the computer while Hands worked
//   own         read: a line per act Hands injected (lib/hands/act.py), so its own input is not counted as yours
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
    property string step: ""               // the step in progress, in the engine's words ("Drafting the email")
    property string engine: ""
    property string session: ""
    property bool teaching: false
    readonly property string provider: ({claude: "Claude Code", codex: "Codex", anthropic: "Anthropic", openai: "OpenAI"})[engine] ?? engine
    readonly property bool paused: on && mode === "paused"
    readonly property bool working: on && mode === "working"
    // A state.json left by an engine that is gone (it was killed outright, so it could not say "off") does not
    // keep the Core saying Hands is on: its pid is asked when the state turns on (a shell started after the
    // engine died reads the file it left), and again when you come back to the computer while Hands is not working.
    property bool alive: true
    function readState(text) {
        let s = {};
        try { s = JSON.parse(text); } catch (e) { s = {}; }
        const now = s?.on === true;
        const next = now ? String(s.session ?? "") : "";
        if (!now || next !== session) {
            answeredId = ""; answeredAt = 0;
            if (session) { items = []; rev = -1; ask = null; }
        }
        session = next;
        teaching = now && s.teaching === true;
        mode = now ? String(s.mode ?? "listening") : "";
        step = now ? String(s.step ?? "") : "";
        engine = String(s?.engine ?? "");
        const was = on;
        on = now;
        if (now && (!was || !alive)) { alive = true; pidCheck.running = true; }
        if (!now) { items = []; rev = -1; ask = null; }
    }
    property Process pidCheck: Process {
        command: ["sh", "-c", 'p=$(cat "$1/pid" 2>/dev/null) && [ -n "$p" ] && kill -0 "$p" 2>/dev/null', "sh", hands.dir]
        onExited: code => { hands.alive = code === 0; if (code !== 0) { hands.items = []; hands.ask = null; } }
    }
    readonly property bool shown: on && alive
    // What it is doing, as the Core says it in its outermost slot (Core/Rest.qml, and the mark kept while the Core
    // is away, Core/Core.qml).
    readonly property string handsWords: !shown ? "" : mode === "paused" ? Words.tr("Hands · paused, you have it")
        : mode === "listening" ? Words.tr("Hands · listening")
        : mode === "stopping" ? Words.tr("Hands · stopping")
        : step !== "" ? Words.tr("Hands · {step}", { step: step })
        : mode === "waiting" ? Words.tr("Hands · waiting on you") : Words.tr("Hands · working")

    // --- What it draws (draw.json): the items as the engine wrote them, every output's.
    property var items: []
    property int rev: -1
    function readDraw(text) {
        let d = null;
        try { d = JSON.parse(text); } catch (e) { return; }   // half a file cannot happen (rename), but a bad one keeps the last
        const r = Number(d?.rev ?? 0);
        if (r === rev) return;
        rev = r;
        items = Array.isArray(d?.items) ? d.items.filter(i => i && typeof i === "object" && i.id !== undefined) : [];
    }

    // --- A question (ask.json): {"id", "kind", "question", "detail", "countdown", "yes", "no"}. Once answered here
    // it is put away at once, even while the engine has not yet taken the file back.
    property var ask: null
    property string answeredId: ""
    property double answeredAt: 0
    readonly property bool asking: shown && ask !== null && String(ask.id ?? "") !== "" && String(ask.id) !== answeredId
    function readAsk(text) {
        let a = null;
        try { a = JSON.parse(text); } catch (e) { a = null; }
        ask = a && a.question ? a : null;
    }
    // Enter is yes, Esc is no. Written whole and renamed into place, the id as an argument, never in the script.
    function answer(yes) {
        if (!asking) return;
        const id = String(ask.id);
        answeredId = id; answeredAt = Date.now();
        Quickshell.execDetached(["sh", "-c", 'printf "%s %s\\n" "$2" "$3" > "$1/answer.tmp" && mv -f "$1/answer.tmp" "$1/answer"',
                                 "sh", dir, id, yes ? "yes" : "no"]);
    }

    function start() { Quickshell.execDetached(["takumi", "hands", "start"]); }
    function stop() { Quickshell.execDetached(["takumi", "hands", "stop"]); }
    // The same controls work from the Palette, the session field and held speech.
    // A longer instruction such as "stop the music" stays an instruction.
    function action(text, source) {
        const request = String(text).trim();
        const key = request.toLowerCase().replace(/[.!?]+$/, "").trim();
        if (["stop", "stop hands", "hands stop"].includes(key))
            return { title: Words.tr("Stop Hands"), icon: "stop", run: ["takumi", "hands", "stop"] };
        if (["hold to talk", "stop listening"].includes(key))
            return { title: Words.tr("Hold to talk"), icon: "mic", run: ["takumi", "hands", "listen", "held"] };
        if (source === "typed" && key === "talk freely")
            return { title: Words.tr("Talk freely"), icon: "mic", run: ["takumi", "hands", "listen", "free"] };
        const resume = (paused || teaching) && ["go on", "resume", "continue", "next step"].includes(key);
        return { title: resume ? (teaching ? Words.tr("Next step") : Words.tr("Resume")) : "",
                 icon: resume ? "play" : "pointer",
                 run: ["takumi", "hands", "tell", "--session", session, "--from", source, "--", resume ? "go on" : request] };
    }

    // --- You first. While Hands works, any input that is not its own pauses it: niri says the seat stopped being
    // idle (an idle monitor with a timeout of one second, apps' inhibitors ignored), and unless Hands wrote an act
    // in `own` within 400 ms of that moment, a line goes to `touched` and the engine pauses before its next act.
    // Input to the Core itself (the Palette, a question, talking) is you talking to Hands, not taking over, and an
    // answer's own key press is not counted either.
    property bool coreBusy: false          // the Core holds the keyboard: shell.qml binds it
    readonly property int ownWindow: 400
    property IdleMonitor idle: IdleMonitor {
        enabled: hands.shown
        timeout: 1
        respectInhibitors: false
        onIsIdleChanged: if (!isIdle) hands.inputSeen(Date.now())
    }
    property double seenAt: 0
    function inputSeen(at) {
        if (on && !working && !pidCheck.running) pidCheck.running = true;   // back at the computer: is it still there?
        if (!working || coreBusy || asking || at - answeredAt < 1500) return;
        seenAt = at;
        if (!ownReader.running) ownReader.running = true;
    }
    // Whether a time is within ownWindow of any of the last acts Hands wrote ("<epoch_ms> <kind>" lines).
    function ownNear(text, at) {
        return String(text ?? "").split("\n").some(l => { const t = Number(l.split(" ")[0]); return t > 0 && Math.abs(at - t) <= ownWindow; });
    }
    property Process ownReader: Process {
        command: ["sh", "-c", 'tail -n 4 "$1/own" 2>/dev/null || true', "sh", hands.dir]
        stdout: StdioCollector {
            onStreamFinished: {
                if (hands.ownNear(this.text, hands.seenAt) || !hands.working) return;
                Quickshell.execDetached(["sh", "-c", 'printf "%s\\n" "$2" >> "$1/touched"', "sh", hands.dir, String(Math.round(hands.seenAt))]);
            }
        }
    }

    // --- Its pace (~/.config/takumi/hands.toml, takumi hands pace): "fastest" shows as a small mark in the Core.
    property bool fastest: false
    property FileView settings: FileView {
        path: Quickshell.env("HOME") + "/.config/takumi/hands.toml"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: hands.fastest = /^pace\s*=\s*"fastest"/m.test(text())
        onLoadFailed: hands.fastest = false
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
