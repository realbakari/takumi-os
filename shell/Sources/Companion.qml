// Talking to Takumi (docs/voice.md). The Core is the companion: its emblem is a face that listens, and this is
// what it is doing. One instance in shell.qml, shared by every screen's Core (Core/Voice.qml draws it).
//
//   listening  the microphone is open: the face is a wave that follows your voice
//   writing    what you said is being written down, on this computer (takumi voice listen)
//   asking     your words went to Intent as a conversation in the Core (Open.qml): the edge shimmers
//   speaking   the answer, in words, and aloud when spoken replies are on (takumi voice say --reply)
//
// Holding Super+Space: niri runs a key's action when it goes down, never when it comes up, and repeats it while
// it is held (280 ms, then every 25 ms: config/niri/takumi/defaults.kdl). The key adds the time of each press
// to $XDG_RUNTIME_DIR/takumi-core-key, which is watched here. The first press opens the Palette at once, as a tap
// always has. Two presses close together while the key was never let go are the key repeating, so it is held:
// the Core listens. When the presses stop coming, or the Core sees the modifier let go, what you said is sent.
// While Hands is on (docs/hands.md), what you said goes to it instead (takumi hands tell), not to Intent.
import QtQuick
import Quickshell
import Quickshell.Io
import "../Look"
import "../Hands"
import "../Look/Hold.js" as Hold

QtObject {
    id: companion
    required property var core

    property string mode: ""          // "", "listening", "writing", "asking", "speaking"
    property string words: ""          // what the Core says: what it heard, then its answer
    property string detail: ""         // under the words: what to do, or the step Intent is on
    property real level: 0             // 0..1: the voice the wave follows, yours or its own
    property string mood: ""           // "happy", "sad", "puzzled": played once on the face (Parts/Face.qml)
    property int moodSerial: 0
    property bool byKey: false         // listening while the key is held: letting go sends
    readonly property bool active: mode !== ""
    readonly property bool hearing: mode === "listening"

    function feel(m) { mood = m; moodSerial += 1; }
    function clear() { mode = ""; words = ""; detail = ""; level = 0; byKey = false; }

    // --- The key: each press judged by the one before it (Look/Hold.js) ---
    property var keyState: Hold.fresh()
    property bool finishingHold: false
    function key(at) {
        at = at || Date.now();
        // Escape, a missing model, or a disconnected mic can end recording
        // before the held key stops repeating. Do not reopen the recorder.
        if ((finishingHold || mode === "writing") && at - keyState.lastKey < Hold.gapMax) { keyState = Object.assign({}, keyState, { lastKey: at }); return; }
        finishingHold = false;
        const r = Hold.press(keyState, at, core.openOn !== "", hearing && byKey);
        keyState = r.state;
        switch (r.action) {
        case "keep": letGo.restart(); break;
        case "listen": holdCheck.stop(); listen(true); break;
        case "wait": holdCheck.restart(); break;
        case "open": if (mode === "speaking") quiet(); core.show(); break;
        case "close": core.toggle(); break;
        }
    }
    // The Core saw a key go up or another key go down: the next press of Super+Space is a new one.
    function keySeen() { finishingHold = false; keyState = Object.assign({}, keyState, { letGo: true }); if (hearing && byKey) stop(); }
    // One press came after the Palette opened and no second followed: a new press, which closes it.
    property Timer holdCheck: Timer {
        interval: 250
        onTriggered: { companion.keyState = Object.assign({}, companion.keyState, { repeats: 0, letGo: true }); companion.core.toggle(); }
    }
    // The presses stopped coming: the key was let go. Judged by the last press's own time, after reading what the
    // file holds now: a busy shell may not have looked at the newest presses yet.
    property Timer letGo: Timer {
        interval: 600
        onTriggered: {
            if (!companion.hearing || !companion.byKey) return;
            companion.keyWatch.reload();
            if (Date.now() - companion.keyState.lastKey < interval) restart(); else companion.stop();
        }
    }
    // The key adds the time of each press here, a line each, in ms (spawn-sh in niri's binds). Every press is
    // judged by when niri ran it, in order, however late the shell looks: opening the Palette keeps a computer
    // drawing without a GPU busy for a moment, just when the repeats come. The file is made first so it can be
    // watched; what it held before the shell started is no press, and it is emptied after a quiet moment.
    readonly property string keyFile: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/takumi-core-key"
    property Process keyMaker: Process {
        running: true
        command: ["sh", "-c", 'touch "$1"', "sh", companion.keyFile]
        onExited: keyWatch.path = companion.keyFile
    }
    // Named shortcuts use the same ordered stream as the space key, but
    // never count towards its hold threshold. Only fixed navigation targets
    // are accepted here. Free text and commands stay on the ordinary IPC.
    function shortcut(line) {
        const parts = line.split(":");
        const at = Number(parts[0]);
        if (!(at > 0 && Math.abs(Date.now() - at) < 5000)) return;
        if (parts.length === 1) { key(at); return; }
        if (parts.length !== 2) return;
        const name = parts[1];
        const panels = ["quick", "today", "keys", "sound", "display", "network", "cockpit", "messages", "spaces"];
        const grids = ["apps", "themes", "emoji"];
        if (name !== "open" && !panels.includes(name) && !grids.includes(name)) return;
        holdCheck.stop();
        keySeen();
        if (name === "open") core.show();
        else if (grids.includes(name)) core.search(name === "emoji" ? ":" : name);
        else core.open_(name);
    }
    property int keyLines: -1          // lines of the file already judged; -1 until it is first read
    property FileView keyWatch: FileView {
        watchChanges: true
        blockLoading: true                 // a line or two: read at once, so the let-go check sees the newest press
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            const lines = text().split("\n").filter(l => l.trim() !== "");
            if (companion.keyLines < 0 || lines.length < companion.keyLines) companion.keyLines = companion.keyLines < 0 ? lines.length : 0;
            for (let i = companion.keyLines; i < lines.length; i++) {
                companion.shortcut(lines[i]);
            }
            companion.keyLines = lines.length;
            companion.keyTidy.restart();
        }
    }
    property Timer keyTidy: Timer {
        interval: 5000
        onTriggered: if (companion.keyLines > 0 && !companion.hearing) { companion.keyLines = 0; companion.keyEmptier.running = true; }
    }
    property Process keyEmptier: Process { command: ["sh", "-c", ': > "$1"', "sh", companion.keyFile] }

    // --- Listening ---
    function listen(held) {
        if (ear.starting || ear.running || mode === "asking") return;
        ear.starting = true; ear.cancelled = false; ear.heard = ""; ear.last = "";
        ear.forHands = HandsState.shown;
        ear.session = HandsState.session;
        if (held) letGo.restart();
        quiet();
        byKey = !!held;
        core.close();
        mode = "listening"; words = ""; level = 0;
        detail = held ? (HandsState.shown ? Words.tr("Let go to tell Hands") : Words.tr("Let go to send")) : Words.tr("Listening…");
        ear.command = held ? ["takumi", "voice", "listen"] : ["takumi", "voice", "listen", "--until-quiet"];
        ear.running = true;
    }
    function stop() {
        if (!hearing) return;
        letGo.stop();
        mode = "writing"; detail = Words.tr("Writing it down…"); level = 0;
        if (!ear.starting && ear.running) ear.write("stop\n");
    }
    // Esc while it listens or writes down: nothing is written down or sent.
    function cancel() {
        letGo.stop();
        if (byKey && !keyState.letGo) finishingHold = true;
        ear.cancelled = true;
        if (!ear.starting && ear.running) ear.signal(15);
        clear();
    }
    property Process ear: Process {
        property bool forHands: false
        property string session: ""
        property bool cancelled: false
        property bool starting: false
        property string heard: ""
        property string last: ""
        stdinEnabled: true
        onStarted: {
            starting = false;
            if (cancelled) companion.ear.signal(15);
            else if (companion.mode === "writing") companion.ear.write("stop\n");
        }
        // Lines still coming from an ear that was cancelled (Esc) are stale: they would put its level and notes back
        // on a Core that has moved on.
        stdout: SplitParser {
            onRead: line => {
                if (companion.ear.cancelled) return;
                if (line.startsWith("level ")) { companion.level = Math.max(0, Math.min(1, Number(line.slice(6)) / 100 || 0)); return; }
                if (line.startsWith("note ")) { companion.mode = "writing"; companion.detail = Words.tr(line.slice(5)); return; }
                if (line.startsWith("heard ")) { companion.ear.heard = line.slice(6).trim(); return; }
                if (line.trim()) companion.ear.last = line.trim();
            }
        }
        onExited: code => {
            starting = false;
            if (cancelled) return;
            companion.letGo.stop();
            if (companion.byKey && !companion.keyState.letGo) companion.finishingHold = true;
            companion.byKey = false;
            if (code === 0 && heard !== "") { companion.ask(heard); return; }
            if (code === 3) {
                companion.clear();
                companion.core.search(Words.tr("Set up dictation"));
                return;
            }
            companion.answer(code === 4 ? Words.tr("Nothing heard") : (last ? Words.tr(last) : Words.tr("That did not work")),
                             code === 4 ? Words.tr("speak a little closer, then try again") : "", code === 4 ? "puzzled" : "sad", false);
        }
    }

    // --- Asking: the words go to Intent as a conversation in the Core, as typed words would; to Hands while it is on, in
    // whose row they then stand (Core/HandsFace.qml). Only what changed how it listens, or words for a Hands that works
    // on another screen, are answered.
    property Process delivery: Process {
        property string result: ""
        onExited: code => {
            if (companion.mode !== "asking") return;
            if (code === 0) { if (result === "") companion.clear(); else companion.answer(result, "", "", false); }
            else companion.answer(Words.tr("Hands could not take that request"), "", "sad", false);
        }
    }
    function ask(text) {
        if (ear.forHands !== HandsState.shown || (ear.forHands && (!ear.session || ear.session !== HandsState.session))) {
            answer(Words.tr("Session changed. Nothing sent."), "", "", false);
            return;
        }
        if (ear.forHands) {
            const action = HandsState.action(text, "voice-held");
            mode = "asking"; words = text; detail = ""; level = 0;
            delivery.result = action.title || (["", core.target()].includes(HandsState.output) ? "" : Words.tr("Told Hands"));
            if (delivery.result === "") HandsState.told(text);
            delivery.command = action.run;
            delivery.running = true;
            return;
        }
        mode = "asking"; words = text; detail = Words.tr("Thinking…"); level = 0;
        core.ask({ id: "intent:" + text, title: text, subtitle: Words.tr("Ask the assistant"), icon: "mic", kind: "Intent", converse: true,
                   voice: true, run: ["takumi", "intent", "ask", text] });
    }
    // The conversation's step, from Open.qml: what Intent is doing now.
    function step(text) { if (mode === "asking" && text) detail = text; }

    function over() {
        const all = words, whole = !ofAsk || all.length <= 160;
        clear();
        if (!whole) core.offer("quote", Words.tr("Ask"), all, "ask:", 8);
    }

    // --- Answering: in words in the Core, and aloud when spoken replies are on ---
    property bool ofAsk: false         // the assistant's answer: one too long for the capsule is offered whole, in Ask
    function answer(text, under, m, speak, asked) {
        ofAsk = asked === true;
        holdShown.stop(); linger.stop();
        mode = "speaking"; words = text; detail = under || ""; level = 0;
        feel(m || "");
        if (speak && text) {
            mouth.running = false;
            mouth.command = ["takumi", "voice", "say", "--reply", "--levels", text];
            mouth.running = true;
        } else holdShown.restart();
    }
    // Stops speaking now (a new press of the key, Esc).
    function quiet() { holdShown.stop(); linger.stop(); if (mouth.running) mouth.signal(15); if (mode === "speaking") clear(); }
    // The voice's level moves the face only while it speaks: a voice stopped by a new press (quiet, then listening)
    // still has lines on their way, and the wave would follow them instead of your voice.
    property Process mouth: Process {
        stdout: SplitParser { onRead: line => { if (companion.mode === "speaking" && line.startsWith("level ")) companion.level = Math.min(1, Number(line.slice(6)) / 100); } }
        // Said aloud: the words go a moment after the voice. Not said (replies off, no voice): time to read them.
        onExited: code => {
            if (companion.mode !== "speaking") return;
            companion.level = 0;
            if (code === 0) companion.linger.restart(); else companion.holdShown.restart();
        }
    }
    property Timer linger: Timer { interval: 1600; onTriggered: if (companion.mode === "speaking") companion.over() }
    // The words stay long enough to read: two seconds, and more for a longer answer.
    property Timer holdShown: Timer {
        interval: Math.min(9000, Math.max(2200, companion.words.length * 55))
        onTriggered: if (companion.mode === "speaking") companion.over()
    }
}
