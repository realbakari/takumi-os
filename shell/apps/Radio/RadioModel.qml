// What Radio knows: what is playing (`takumi radio now`, every two seconds: the station, what it says it is
// playing, kept and heard stations, here), the stations listed (most listened to near here, or what was
// searched for), and the sound's level as it comes out, while something plays. Every change is a
// `takumi radio` command. See docs/radio.md.
import QtQuick
import Quickshell
import Quickshell.Io
import "../Look"

Item {
    id: store
    visible: false

    property var now: ({ playing: false })
    property var kept: []
    property var heard: []
    property var here: null
    property string country: ""
    property var near: []
    property var found: []
    property string words: ""          // what was searched for; empty, the stations near here
    property bool asking: false
    property bool failed: false        // the directory did not answer
    property string starting: ""       // the id of a station asked to play, until it does
    readonly property bool playing: now.playing === true
    readonly property var station: playing ? now.station : null
    readonly property var listed: words !== "" ? found : near
    readonly property bool isKept: station !== null && kept.some(k => k.id === station.id)

    // The level: twenty readings a second while something plays, the last twelve seconds kept.
    property var peaks: []
    property int beat: 0

    function read() { if (!reading.running) reading.running = true; }
    function act(words) { Quickshell.execDetached(["takumi", "radio"].concat(words)); again.restart(); }
    function play(id) { starting = id; act(["play", id]); }
    function search(w) {
        words = w.trim();
        failed = false;
        if (words === "") return;
        asking = true;
        finder.command = ["takumi", "radio", "find", "--json"].concat(words.split(/\s+/));
        finder.running = true;
    }
    // Asks the directory again, after it did not answer: what was searched for, or the stations near here.
    function retry() {
        if (words !== "") { search(words); return; }
        failed = false;
        asking = true;
        nearby.running = true;
    }
    function size(n) { return n >= 1000 ? (Math.round(n / 100) / 10) + "k" : String(n); }

    Component.onCompleted: { read(); asking = true; nearby.running = true; }
    Timer { interval: Sizes.every; running: true; repeat: true; onTriggered: store.read() }
    Timer { id: again; interval: 600; onTriggered: store.read() }

    Process {
        id: reading
        command: ["takumi", "radio", "now"]
        stdout: StdioCollector {
            onStreamFinished: {
                let j = null;
                try { j = JSON.parse(text); } catch (e) { return; }
                store.now = j;
                store.kept = j.kept ?? [];
                store.heard = j.heard ?? [];
                store.here = j.here ?? null;
                store.country = j.country ?? "";
                if (j.playing && j.station && j.station.id === store.starting) store.starting = "";
            }
        }
    }
    Process {
        id: nearby
        command: ["takumi", "radio", "near", "--json"]
        stdout: StdioCollector { onStreamFinished: { try { store.near = JSON.parse(text); } catch (e) { store.failed = true; } store.asking = false; } }
        onExited: code => { if (code !== 0) { store.failed = true; store.asking = false; } }
    }
    Process {
        id: finder
        stdout: StdioCollector { onStreamFinished: { try { store.found = JSON.parse(text); } catch (e) { store.found = []; } store.asking = false; } }
        onExited: code => { if (code !== 0) { store.failed = true; store.asking = false; } }
    }
    Process {
        id: meter
        command: ["takumi", "audio", "level"]
        running: store.playing && !store.now.paused
        stdout: SplitParser {
            onRead: line => {
                const p = parseFloat(line.split(" ")[0]);
                if (isNaN(p)) return;
                store.peaks.push(p);
                if (store.peaks.length > Sizes.kept) store.peaks.shift();
                store.beat++;
            }
        }
    }
}
