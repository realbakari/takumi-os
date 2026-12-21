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
    property bool restartOnExit: false
    signal heard(string words)

    function begin(held) {
        if (proc.running || restartOnExit) return;
        mode = "listening"; level = 0; heardWords = ""; problem = ""; needsSetup = false; cancelled = false;
        proc.command = held ? ["takumi", "voice", "listen"] : ["takumi", "voice", "listen", "--until-quiet"];
        proc.running = true;
    }
    // A short press changes recording mode. Wait for the old recorder
    // to release the microphone, and let Escape withdraw the restart.
    function untilQuiet() {
        if (!proc.running || cancelled) return;
        restartOnExit = true;
        cancelled = true;
        proc.signal(15);
    }
    function release() { if (proc.running && !cancelled && mode === "listening") { proc.write("\n"); mode = "writing"; } }
    // Esc, or the window closing: nothing is written down or sent.
    function cancel() {
        restartOnExit = false;
        cancelled = true;
        if (proc.running) proc.signal(15);
        mode = ""; level = 0; heardWords = "";
    }

    Process {
        id: proc
        property string last: ""
        stdinEnabled: true
        onRunningChanged: if (running) last = ""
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
            if (ear.restartOnExit) {
                Qt.callLater(() => {
                    if (!ear.restartOnExit) return;
                    ear.restartOnExit = false;
                    ear.begin(false);
                });
                return;
            }
            const wasCancelled = ear.cancelled;
            ear.mode = ""; ear.level = 0;
            if (wasCancelled) return;
            if (exitCode === 0 && ear.heardWords !== "") { ear.heard(ear.heardWords); return; }
            ear.needsSetup = exitCode === 3;
            ear.problem = exitCode === 4 ? Words.tr("Nothing heard. Hold the microphone and speak, then let go.")
                : exitCode === 3 ? Words.tr("Talking needs dictation’s speech model on this computer first.")
                : (proc.last || Words.tr("The microphone did not work."));
        }
    }
}
