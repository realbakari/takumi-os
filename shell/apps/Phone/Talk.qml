// A conversation with one takumi command, as the Core has them (lib/core.sh): it runs with TAKUMI_CORE=1 and its
// stdin open and speaks a line at a time: ask, secret, confirm, note, wrong, done. Phone uses it for pairing (takumi
// phone pair) and for installing what photos need (takumi phone photos --setup); a password goes through the Core's
// own approval (takumi approve askpass), never through this window.
import QtQuick
import Quickshell.Io
import "../Look"

Item {
    id: talk
    visible: false
    property var question: null        // {kind: ask|confirm, prompt, shown}
    property string note: ""
    property string said: ""           // the last word, on done or on failure
    property string lastLine: ""
    property bool live: false
    property bool ended: false
    property int code: 0
    property bool stopped: false
    property bool consented: false     // a confirm is answered yes at once
    signal finished(int code)

    function start(argv) {
        if (proc.running) return;
        question = null; note = ""; said = ""; lastLine = ""; ended = false; code = 0; stopped = false; live = true;
        proc.command = argv;
        proc.running = true;
    }
    function heard(line) {
        const sp = line.indexOf(" "), word = sp < 0 ? line : line.slice(0, sp), rest = sp < 0 ? "" : line.slice(sp + 1);
        switch (word) {
        case "ask": case "secret": case "confirm": case "decide":
            // Asked for already by a press that named it ("Install sshfs"): its one confirm is that press.
            if (consented && word === "confirm") { proc.write("yes\n"); note = ""; return; }
            question = { kind: word === "confirm" || word === "decide" ? "confirm" : "ask", prompt: rest.replace(/^\d+ /, ""), shown: Date.now() };
            return;
        case "note": case "wrong": question = null; note = rest; return;
        case "done": question = null; said = rest; return;
        default: if (line.trim()) { lastLine = line.trim(); note = lastLine; }
        }
    }
    // An answer that came a moment after the question appeared is taken: the Enter that started it must not answer it.
    function reply(text) {
        if (!question || !proc.running || Date.now() - question.shown < Style.answerGuard) return;
        proc.write(text + "\n");
        question = null;
    }
    function stop() { if (proc.running) { stopped = true; proc.signal(15); } }

    Process {
        id: proc
        environment: ({ TAKUMI_CORE: "1" })
        stdinEnabled: true
        stdout: SplitParser { onRead: line => talk.heard(line) }
        stderr: SplitParser { onRead: line => { if (line.trim()) talk.lastLine = line.trim(); } }
        onExited: (exitCode, exitStatus) => {
            talk.code = exitCode;
            talk.live = false;
            talk.ended = true;
            talk.question = null;
            if (talk.stopped) talk.said = Words.tr("Stopped. Nothing changed.");
            else if (exitCode !== 0 && talk.said === "") talk.said = talk.lastLine || talk.note || Words.tr("That did not work.");
            talk.finished(exitCode);
        }
    }
}
