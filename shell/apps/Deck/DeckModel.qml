// What the Audio Deck knows: every output, microphone, app that plays or listens, and player, as
// `takumi audio deck` says them (lib/audio.sh), read every two seconds and after anything is changed; and the
// output's level as it sounds now, twenty readings a second from `takumi audio level`, the last twelve seconds
// kept for the trace. The commands do the work: a fader, a mute and a choice of output are each one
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
    property string failed: ""         // why the last reading gave nothing, in words; "" when it worked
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
    property int beat: 0
    property bool metered: true        // false once the level's reader has ended: no reader for it, or no sound server
    readonly property real loudest: { beat; let m = 0; for (const p of peaks) if (p > m) m = p; return m; }
    property bool quiet: true          // every reading kept is silence: nothing to repaint

    function db(v) { return v > 0 ? Math.max(Sizes.floor * 2, 20 * Math.log(v) / Math.LN10) : -Infinity; }
    function dbWords(v) { return v > 0.00002 ? (Math.round(db(v)) + " dB").replace("-", "−") : Words.tr("silence"); }

    function read() { if (!deck.running) { deck.running = true; stuck.restart(); } }
    function act(words) { Quickshell.execDetached(["takumi", "audio"].concat(words)); again.restart(); }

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
                const said = deckErr.text.trim().split("\n").pop();
                store.failed = stuck.gaveUp ? Words.tr("The sound server did not answer")
                             : said !== "" ? said : Words.tr("The sound server gave nothing to show");
                stuck.gaveUp = false;
                return;
            }
            store.failed = "";
            stuck.gaveUp = false;
            store.running = j.running === true;
            // A data poll must not destroy a delegate mid-grab. The next read
            // (also scheduled after a release) catches any deferred changes.
            if (store.adjusting) return;
            store.outputs = j.outputs ?? [];
            store.inputs = j.inputs ?? [];
            const playing = j.playing ?? [];
            if (JSON.stringify(playing) !== JSON.stringify(store.playing)) store.playing = playing;
            store.listening = j.listening ?? [];
            store.players = j.players ?? [];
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

    Process {
        id: meter
        command: ["takumi", "audio", "level"]
        running: true
        stdout: SplitParser {
            onRead: line => {
                const at = line.indexOf(" ");
                const p = parseFloat(line.slice(0, at)), l = parseFloat(line.slice(at + 1));
                if (isNaN(p) || isNaN(l)) return;
                if (p === 0 && store.quiet && store.peaks.length >= Sizes.kept) return;   // silence after silence
                store.peaks.push(p);
                if (store.peaks.length > Sizes.kept) store.peaks.shift();
                store.peak = p; store.level = l;
                store.quiet = p === 0 && store.peaks.every(v => v === 0);
                store.beat++;
            }
        }
        onExited: store.metered = false
    }

    Component.onCompleted: read()
}
