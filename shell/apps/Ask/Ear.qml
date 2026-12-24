// Ask's ear: `takumi voice listen`, the Core's own (docs/voice.md). Held, it listens until let go (a line on its
// stdin); tapped, until you stop speaking. It speaks in lines: `level <0-100>`, `note <words>` while it writes
// down, and last `heard <words>`. What it heard goes to Intent as a typed request would. The sound stays on this
// computer; only the words leave, to the service you chose for the assistant.
import QtQuick
import Quickshell
import Quickshell.Io
import "../Look"

Item {
    id: ear
    property string mode: ""            // "", "listening", "writing"
    property real level: 0              // 0..1, the voice's loudness while it listens
    property string heardWords: ""
    property string problem: ""         // why it heard nothing it could write down, in words
    property bool needsSetup: false     // dictation's speech model is not on the computer yet
    property bool cancelled: false
    property bool starting: false
    property string pending: ""
    signal heard(string words)

    function begin(held) {
        if (starting || proc.running || mode !== "") return;
        starting = true; pending = ""; proc.last = ""; cancelled = false;
        level = 0; heardWords = ""; dismiss(); mode = "listening";
        proc.command = held ? ["takumi", "voice", "listen"] : ["takumi", "voice", "listen", "--until-quiet"];
        proc.running = true;
    }
    function dismiss() { problem = ""; needsSetup = false; }
    // Keep the same recording across a tap, including the first syllable.
    // A quick release can arrive before Quickshell has opened stdin.
    function release(tapped) {
        if (cancelled || mode !== "listening") return;
        const command = tapped ? "until-quiet\n" : "stop\n";
        if (starting) pending = command;
        else if (proc.running) proc.write(command);
        if (!tapped) mode = "writing";
    }
    // Esc, or the window closing: nothing is written down or sent.
    function cancel() {
        pending = "";
        cancelled = true;
        if (!starting && proc.running) proc.signal(15);
        mode = ""; level = 0; heardWords = "";
    }

    Process {
        id: proc
        property string last: ""
        stdinEnabled: true
        onStarted: {
            ear.starting = false;
            if (ear.cancelled) proc.signal(15);
            else if (ear.pending) proc.write(ear.pending);
            ear.pending = "";
        }
        stdout: SplitParser {
            onRead: line => {
                if (ear.cancelled) return;
                if (line.startsWith("level ")) { ear.level = Math.max(0, Math.min(1, Number(line.slice(6)) / 100 || 0)); return; }
                if (line.startsWith("note ")) { ear.mode = "writing"; return; }
                if (line.startsWith("heard ")) { ear.heardWords = line.slice(6).trim(); return; }
                if (line.trim()) proc.last = line.trim();
            }
        }
        onExited: (exitCode, exitStatus) => {
            ear.starting = false; ear.pending = "";
            ear.mode = ""; ear.level = 0;
            if (ear.cancelled) return;
            if (exitCode === 0 && ear.heardWords !== "") { ear.heard(ear.heardWords); return; }
            ear.needsSetup = exitCode === 3;
            ear.problem = exitCode === 4 ? Words.tr("Nothing heard. Hold the microphone and speak, then let go.")
                : exitCode === 3 ? Words.tr("Talking needs dictation’s speech model on this computer first.")
                : (proc.last ? Words.tr(proc.last) : Words.tr("The microphone did not work."));
        }
    }
}
