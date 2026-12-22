// One conversation with a takumi command, as the Core has them (lib/core.sh), for a window that holds one
// (Computer Health, Updates): the command runs with TAKUMI_CORE=1 and
// its stdin open, and speaks a line at a time. Each note becomes a step the window lists, a question waits for an
// answer, done is the last word. A password goes through sudo's helper, which asks in the Core, not here. A late line
// from a conversation that was stopped or replaced is dropped: each start has its own generation. See docs/health.md
// and docs/updates.md.
import QtQuick
import Quickshell
import Quickshell.Io
import "../Look"

Item {
    id: talk
    visible: false
    property string heading: ""          // what runs, in the window's words: "Fixing what is safe"
    property var steps: []               // what it said while it worked, in order
    property var question: null          // {kind: ask|secret|confirm, careful, prompt, shown}
    property string said: ""             // the last word
    property string lastLine: ""
    property bool live: false
    property bool ended: false
    property int code: 0
    property bool stopped: false
    property bool declined: false        // the last question was answered no: what follows is calm, not a failure
    property bool saidDone: false        // the command finished with its own last word
    // Red only when it went wrong: not for a question answered no, nor for a stop asked for.
    readonly property bool failed: ended && code !== 0 && !saidDone && !declined && !stopped
    property int generation: 0
    signal finished(int code)

    function start(argv, title) {
        if (proc.running) return;
        generation++;
        heading = title; steps = []; question = null; said = ""; lastLine = "";
        ended = false; code = 0; stopped = false; declined = false; saidDone = false; live = true;
        proc.gen = generation;
        proc.command = argv;
        proc.running = true;
    }
    function step(text) { if (text) steps = steps.concat([text]); }
    function heard(line, gen) {
        if (gen !== generation) return;
        const sp = line.indexOf(" "), word = sp < 0 ? line : line.slice(0, sp);
        let rest = sp < 0 ? "" : line.slice(sp + 1);
        switch (word) {
        case "ask": case "secret": case "confirm": case "decide": {
            const timed = word === "confirm" ? rest.match(/^(\d+) (.*)$/) : null;
            if (timed) rest = timed[2];
            question = { kind: word === "decide" ? "confirm" : word, careful: word === "decide", prompt: rest, shown: Date.now() };
            return;
        }
        case "note": question = null; step(rest); return;
        case "wrong": question = null; step(rest); return;
        case "done": question = null; said = rest; saidDone = true; return;
        case "card": {
            question = null;
            try { const c = JSON.parse(rest); said = [c.title, c.detail].filter(Boolean).map(w => Words.tr(w)).join(" · "); } catch (e) {}
            return;
        }
        default: if (line.trim()) { lastLine = Words.tr(line.trim()); step(lastLine); }
        }
    }
    // The answer leaves the screen the moment it is sent.
    function reply(text) {
        if (!question || !proc.running) return;
        declined = question.kind === "confirm" && text === "no";
        proc.write(text + "\n");
        question = null;
    }
    // A question that has just appeared ignores an answer for a moment: a press meant for what came before must
    // not answer it.
    function ready() { return question !== null && Date.now() - question.shown >= Style.answerGuard; }
    function stop() { if (proc.running) { stopped = true; proc.signal(15); killer.start(); } }
    Timer { id: killer; interval: 2000; onTriggered: if (proc.running) proc.signal(9) }

    Process {
        id: proc
        property int gen: 0
        environment: ({ TAKUMI_CORE: "1" })
        stdinEnabled: true
        stdout: SplitParser { onRead: line => talk.heard(line, proc.gen) }
        stderr: SplitParser { onRead: line => { if (proc.gen === talk.generation && line.trim()) talk.lastLine = line.trim(); } }
        onExited: (exitCode, exitStatus) => {
            killer.stop();
            if (proc.gen !== talk.generation) return;
            talk.code = exitCode;
            talk.live = false;
            talk.ended = true;
            talk.question = null;
            if (talk.stopped) talk.said = Words.tr("Stopped. What already ran stays done.");
            else if (talk.said === "") talk.said = talk.lastLine || (exitCode === 0 ? Words.tr("Done") : Words.tr("That did not work."));
            talk.finished(exitCode);
        }
    }
}
