// What the Audio Deck knows: every output, microphone, app that plays or listens, and player, as
// `takumi audio deck` says them (lib/audio.sh), read every two seconds and after anything is changed; and the
// output's level as it sounds now, twenty readings a second from `takumi audio level`, the last twelve seconds
// kept for the trace, read only while there is an output to hear. The commands do the work: a fader, a mute and a choice of output are each one
// `takumi audio` command. See docs/deck.md.
import QtQuick
import Quickshell
import Quickshell.Io
import "../Look"

Item {
    id: store
    visible: false

    property bool adjusting: false    // a fader has the pointer
    property bool loaded: false
    property bool running: false       // the sound server answers
    property string failed: ""         // why the last reading gave nothing, in Takumi's words; "" when it worked
    property string hint: ""           // a press that did nothing, and why, said in the bar for a moment
    property var outputs: []
    property var inputs: []
    property var playing: []           // apps with a stream out: { id, app, what, percent, muted, running, to }
    property var listening: []         // apps taking a microphone: { id, app, from }
    property var players: []           // { name, status, title, artist }
    readonly property var out: outputs.find(o => o.default) ?? null
    readonly property var mic: inputs.find(i => i.default) ?? null
    readonly property var sounding: playing.filter(p => p.running && !p.muted)
    readonly property var player: players.find(p => p.status === "Playing") ?? (players.length ? players[0] : null)

    // The level: the readings kept (peaks, oldest first), the newest two, and a count the trace repaints on.
    property var peaks: []
    property real peak: 0
    property real level: 0
    // The peak as the figure says it: held half a second, so it is read, not watched flickering.
    property real heldPeak: 0
    property real heldAt: 0
    property int beat: 0
    property bool metered: true        // false once the level's reader has ended: no reader for it, or no sound server
    readonly property real loudest: { beat; let m = 0; for (const p of peaks) if (p > m) m = p; return m; }
    property bool quiet: true          // every reading kept is silence: nothing to repaint

    function db(v) { return v > 0 ? Math.max(Sizes.floor * 2, 20 * Math.log(v) / Math.LN10) : -Infinity; }
    function dbWords(v) { return v > 0.00002 ? (Math.round(db(v)) + " dB").replace("-", "−") : Words.tr("silence"); }

    function read() { if (!deck.running) { deck.running = true; stuck.restart(); } }
    function act(words) { Quickshell.execDetached(["takumi", "audio"].concat(words)); again.restart(); }
    // The output muted or not, said as wanted, and shown at once: a second press before the deck is read again
    // turns it back, instead of sending the same word twice.
    // The test sound: what it said ("Played on Speakers: left, then right", or why not) shows as the hint.
    function test() { if (!tester.running) tester.running = true; }
    Process {
        id: tester
        command: ["takumi", "audio", "test"]
        stdout: StdioCollector { id: testerOut }
        // The command says it in the person's language already (words); only its silence is said here.
        onExited: store.say((testerOut.text || "").trim().split("\n").pop() || Words.tr("The test sound could not be played"))
    }
    function mute(on) {
        if (!out) return;
        outputs = outputs.map(o => o.default ? Object.assign({}, o, { muted: on }) : o);
        act(on ? ["volume", "mute", "--on"] : ["volume", "unmute"]);
    }
    function say(words) { hint = words; hintTimer.restart(); }
    Timer { id: hintTimer; interval: 3000; onTriggered: store.hint = "" }

    Process {
        id: deck
        command: ["takumi", "audio", "deck"]
        stdout: StdioCollector { id: deckOut }
        stderr: StdioCollector { id: deckErr }
        onExited: code => {
            stuck.stop();
            let j = null;
            try { j = code === 0 ? JSON.parse(deckOut.text) : null; } catch (e) {}
            if (!j) {
                // The command's own words (the sound server's errors) are not Takumi's: the window says its own.
                store.failed = stuck.gaveUp ? Words.tr("The sound server did not answer")
                             : Words.tr("The sound server could not be read");
                stuck.gaveUp = false;
                return;
            }
            store.failed = "";
            stuck.gaveUp = false;
            store.running = j.running === true;
            // A data poll must not destroy a delegate mid-grab. The next read
            // (also scheduled after a release) catches any deferred changes.
            if (store.adjusting) return;
            // The same as before is left as it is: nothing is drawn again for it.
            for (const what of ["outputs", "inputs", "playing", "listening", "players"])
                if (JSON.stringify(j[what] ?? []) !== JSON.stringify(store[what])) store[what] = j[what] ?? [];
            store.loaded = true;
        }
    }
    Timer { interval: Sizes.every; running: true; repeat: true; onTriggered: store.read() }
    Timer { id: again; interval: 350; onTriggered: store.read() }
    // A reading that has not ended in this long is stopped, and said, so the window never waits on it unseen.
    Timer {
        id: stuck
        interval: Sizes.patience
        property bool gaveUp: false
        onTriggered: { gaveUp = true; deck.running = false; }
    }

    // The level is read only while there is an output to hear: with none, or with the sound server not
    // answering, the reader stops and the trace is gone, rather than a scale and "Silent" for nothing.
    readonly property bool hearable: loaded && running && failed === "" && out !== null
    // A new default can appear without an intervening silent poll. Its
    // monitor and trace belong to that device, including after reconnect.
    readonly property string monitorRoute: hearable && out ? String(out.serial ?? out.id) : ""
    onMonitorRouteChanged: resetMonitor()
    function resetMonitor() {
        peaks = []; peak = 0; level = 0; heldPeak = 0; heldAt = 0; quiet = true; beat++;
        metered = true;
        if (meter.running && !meter.stopping) { meter.stopping = true; meter.signal(15); }
        else if (monitorRoute && !meter.stopping) meter.running = true;
    }
    Process {
        id: meter
        property bool stopping: false
        command: ["takumi", "audio", "level"]
        stdout: SplitParser {
            onRead: line => {
                if (meter.stopping || !store.monitorRoute) return;
                const at = line.indexOf(" ");
                const p = parseFloat(line.slice(0, at)), l = parseFloat(line.slice(at + 1));
                if (isNaN(p) || isNaN(l)) return;
                if (p === 0 && store.quiet && store.peaks.length >= Sizes.kept) return;   // silence after silence
                store.peaks.push(p);
                if (store.peaks.length > Sizes.kept) store.peaks.shift();
                store.peak = p; store.level = l;
                const now = Date.now();
                if (p >= store.heldPeak || now - store.heldAt > Sizes.hold) { store.heldPeak = p; store.heldAt = now; }
                store.quiet = p === 0 && store.peaks.every(v => v === 0);
                store.beat++;
            }
        }
        // Ended while it was wanted: this computer does not let the output be read. Stopped on purpose: no word.
        onExited: {
            if (!stopping && store.hearable) store.metered = false;
            stopping = false;
            if (store.monitorRoute && store.metered) Qt.callLater(() => {
                if (store.monitorRoute && store.metered && !meter.running && !meter.stopping) meter.running = true;
            });
        }
    }

    // Test the microphone: five seconds of the microphone in use, as it is heard (takumi audio level --mic, which
    // ends by itself). The privacy mark lights while it lasts, as for any app that hears the microphone.
    property bool micTesting: false
    property real micPeak: 0
    function testMic() {
        if (micMeter.running || !mic) return;
        micPeak = 0; micTesting = true; micMeter.running = true;
    }
    Process {
        id: micMeter
        command: ["takumi", "audio", "level", "--mic"]
        stdout: SplitParser { onRead: line => { const p = parseFloat(line); if (!isNaN(p)) store.micPeak = p; } }
        onExited: { store.micTesting = false; store.micPeak = 0; }
    }

    Component.onCompleted: read()
}
