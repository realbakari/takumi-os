// One conversation with a takumi command, as the Core has them (lib/core.sh): the command runs with TAKUMI_CORE=1
// and its stdin open, and speaks a line at a time. With steps on (TAKUMI_INTENT_STEPS=1) Intent and routines also
// say `run <id>` and `step <json>` (lib/intent.sh), which become the cards. A late line from a conversation that
// was stopped or replaced is dropped: each start has its own generation. See docs/routines.md.
import QtQuick
import Quickshell
import Quickshell.Io
import "../Look"

Item {
    id: talk
    property bool steps: true
    property var meta: ({})            // what the window started it for: {kind, request, title, routine}
    property string runId: ""
    property var cards: []             // the steps, by their number, in the order they were proposed
    property ListModel cardModel: ListModel {}   // the same, as {n, json}, for the cards on screen
    property var question: null        // {kind: ask|secret|confirm, careful, prompt, shown, deadline}
    property string note: ""
    property string why: ""            // the assistant's reason for what it proposes (`why`): above the cards until the end
    property real progress: -1          // how far a long step has gone, 0 to 1 (a download); -1 when none is said
    property string said: ""            // the last word, on done
    property string lastLine: ""        // what a failure shows: the last thing it said that was not a question
    property bool wrong: false          // the last answer was wrong: the field shakes and turns red
    property bool live: false
    property bool ended: false
    property int code: 0
    property bool declined: false       // the last question was answered no
    property int generation: 0
    readonly property bool working: live && question === null
    readonly property var waitingCard: {
        if (!live || stopped || question?.kind !== "confirm") return null;
        for (const c of cards) if (c.state === "waiting") return c;
        return null;
    }
    signal finished(int code)

    property var pending: null          // a start asked for while the last one was still ending
    function start(argv, info) {
        generation++;
        meta = info ?? {};
        runId = ""; cards = []; question = null; note = ""; why = ""; progress = -1; said = ""; lastLine = ""; wrong = false;
        ended = false; code = 0; declined = false; stopped = false; live = true;
        cardModel.clear();
        if (proc.running) { pending = argv; terminate(); return; }
        launch(argv);
    }
    function launch(argv) {
        pending = null;
        proc.gen = generation;
        proc.command = argv;
        proc.running = true;
    }
    function heard(line, gen) {
        if (gen !== generation || stopped || !live) return;
        const sp = line.indexOf(" "), word = sp < 0 ? line : line.slice(0, sp);
        let rest = sp < 0 ? "" : line.slice(sp + 1);
        switch (word) {
        case "run": runId = rest.trim(); return;
        case "step": {
            let s = null;
            try { s = JSON.parse(rest); } catch (e) { return; }
            if (!s || !Number.isInteger(s.n)) return;
            const next = cards.slice();
            const i = next.findIndex(c => c.n === s.n);
            if (i < 0) next.push(s); else next[i] = Object.assign({}, next[i], s);
            cards = next;
            // The cards' own list changes in place, so a card already shown is updated, not drawn again.
            const merged = JSON.stringify(i < 0 ? s : next[i]);
            if (i < 0) cardModel.append({ n: s.n, json: merged }); else cardModel.setProperty(i, "json", merged);
            return;
        }
        case "ask": case "secret": case "confirm": case "decide": {
            let deadline = 0;
            const timed = word === "confirm" ? rest.match(/^(\d+) (.*)$/) : null;   // "confirm 10 Keep this?"
            if (timed) { deadline = Date.now() + Number(timed[1]) * 1000; rest = timed[2]; }
            question = { kind: word === "decide" ? "confirm" : word, careful: word === "decide", prompt: rest, shown: Date.now(), deadline: deadline };
            note = "";
            return;
        }
        case "why": why = rest; return;
        case "note": question = null; note = rest; wrong = false; return;
        case "progress": {   // "progress <n> <of> <words>" (core_progress)
            const m = rest.match(/^(\d+) (\d+) ?(.*)$/);
            if (!m) return;
            question = null; wrong = false;
            progress = Number(m[2]) > 0 ? Math.min(1, Number(m[1]) / Number(m[2])) : -1;
            note = m[3];
            return;
        }
        case "began": return;   // for the Core at rest; here the done line says it
        case "wrong": question = null; note = rest; wrong = true; return;
        case "done": question = null; said = rest; return;
        case "card": {
            question = null;
            try { const c = JSON.parse(rest); said = [c.title, c.detail].filter(Boolean).map(w => Words.tr(w)).join(" · "); } catch (e) {}
            return;
        }
        default: if (line.trim()) { lastLine = Words.tr(line.trim()); note = lastLine; }
        }
    }
    // The answer leaves the field the moment it is sent, so a secret is never on screen while the command works.
    function reply(text) {
        if (!question || stopped || !proc.running) return;
        if (question.deadline && Date.now() >= question.deadline) return;
        declined = question.kind === "confirm" && text === "no";
        proc.write(text + "\n");
        question = null;
        wrong = false;
    }
    // A question that has just appeared ignores an answer for a moment: the Enter that started the command,
    // pressed twice, must not also answer it.
    function ready() { return question !== null && Date.now() - question.shown >= Style.answerGuard; }
    property bool stopped: false        // stopped by the person: the end is calm, not a failure
    function terminate() { proc.signal(15); killer.restart(); }
    function stop() {
        if (!live || stopped) return;
        stopped = true;
        pending = null;
        question = null;
        note = Words.tr("Stopping…"); progress = -1;
        if (proc.running) terminate();
        else finish(1);
    }
    function finish(exitCode) {
        code = exitCode;
        live = false;
        ended = true;
        question = null;
        // A killed command cannot send its final step. Retire only the live
        // cards, preserving completed work and the historical transcript.
        const settled = cards.map((card, i) => {
            if (!["running", "waiting", "queued"].includes(card.state)) return card;
            const next = Object.assign({}, card, { state: card.state === "running" ? "interrupted" : "skipped" });
            cardModel.setProperty(i, "json", JSON.stringify(next));
            return next;
        });
        cards = settled;
        if (stopped) said = Words.tr("Stopped. What already ran stays done.");
        // A proposal or an earlier card is never the outcome of a failed run.
        else if (exitCode !== 0) said = lastLine || said || Words.tr("That did not work.");
        finished(exitCode);
    }
    // The command ends its own step and writes down what it did, which takes it up to a second (intent_halt, lib/intent.sh).
    Timer { id: killer; interval: 4000; onTriggered: if (proc.running) proc.signal(9) }

    Process {
        id: proc
        property int gen: 0
        environment: talk.steps ? ({ TAKUMI_CORE: "1", TAKUMI_INTENT_STEPS: "1" }) : ({ TAKUMI_CORE: "1" })
        stdinEnabled: true
        stdout: SplitParser { onRead: line => talk.heard(line, proc.gen) }
        stderr: SplitParser { onRead: line => { if (!talk.stopped && proc.gen === talk.generation && line.trim()) talk.lastLine = line.trim(); } }
        onExited: (exitCode, exitStatus) => {
            killer.stop();
            if (talk.pending) {
                const next = talk.generation;
                Qt.callLater(() => {
                    if (talk.pending && next === talk.generation && !talk.stopped) talk.launch(talk.pending);
                });
            } else if (talk.live && (talk.stopped || proc.gen === talk.generation)) {
                talk.finish(talk.stopped ? 1 : exitCode);
            }
        }
    }
}
