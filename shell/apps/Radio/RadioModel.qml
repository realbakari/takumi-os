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
    readonly property bool asking: words === "" ? nearby.running : finder.running
    readonly property bool failed: words === "" ? nearFailed : searchFailed
    property bool nearFailed: false
    property bool searchFailed: false
    property string requested: ""
    property string failedStation: ""  // the id of a station that was asked to play and did not start
    property string failedName: ""
    property string starting: ""       // the id of a station asked to play, until it does
    property string startingName: ""
    property double startedAt: 0
    readonly property bool playing: now.playing === true
    readonly property var station: playing ? now.station : null
    readonly property var listed: words !== "" ? found : near
    readonly property bool isKept: station !== null && kept.some(k => k.id === station.id)

    // The level: twenty readings a second while something plays, the last twelve seconds kept.
    property var peaks: []
    property int beat: 0

    function read() { if (!reading.running) reading.running = true; }
    function act(args) {
        if (args[0] === "stop") { starting = ""; failedStation = ""; failedName = ""; patience.stop(); }
        Quickshell.execDetached(["takumi", "radio"].concat(args));
        again.restart();
    }
    function openDeck() { Quickshell.execDetached(["takumi", "audio", "open"]); }
    // A station's name, from any list this window has read.
    function nameOf(id) {
        const s = near.concat(found, kept, heard).find(x => x.id === id) || (station && station.id === id ? station : null);
        return s ? s.name : "";
    }
    function play(id) {
        starting = id;
        startingName = nameOf(id);
        startedAt = Date.now();
        failedStation = "";
        failedName = "";
        patience.restart();
        act(["play", id]);
    }
    function failStart() {
        if (starting === "") return;
        patience.stop();
        failedStation = starting; failedName = startingName;
        starting = ""; startingName = "";
    }
    function search(w) {
        words = w.trim();
        failedStation = "";
        searchFailed = false;
        found = [];
        if (words !== "" && !finder.running) startSearch();
    }
    function startSearch() {
        if (words === "" || finder.running) return;
        requested = words;
        finder.command = ["takumi", "radio", "find", "--json"].concat(words.split(/\s+/));
        finder.running = true;
    }
    function finishSearch(code, text) {
        // Only publish a response for the query still shown. Coalesce rapid
        // submissions and forget an outstanding response on Escape.
        if (requested !== words) {
            if (words !== "") Qt.callLater(store.startSearch);
            return;
        }
        let stations = null;
        try { if (code === 0) stations = JSON.parse(text); } catch (e) {}
        searchFailed = !Array.isArray(stations);
        found = searchFailed ? [] : stations;
    }
    function retry() {
        if (words !== "") { search(words); return; }
        nearFailed = false;
        nearby.running = true;
    }
    function playback(j) {
        if (!j || typeof j.playing !== "boolean" || (j.playing && !j.station)) return;
        now = j;
        // Recreating these rows destroys an in-progress press and resets keyboard focus.
        if (JSON.stringify(kept) !== JSON.stringify(j.kept ?? [])) kept = j.kept ?? [];
        if (JSON.stringify(heard) !== JSON.stringify(j.heard ?? [])) heard = j.heard ?? [];
        if (JSON.stringify(here) !== JSON.stringify(j.here ?? null)) here = j.here ?? null;
        country = j.country ?? "";
        // It started when what plays says so: mpv decodes its sound (a codec). A station whose player ended
        // before that, a few seconds after it was asked, did not start.
        const sounding = j.playing && (j.codec ?? "") !== "";
        if (sounding && (j.station.id === starting || j.station.id === failedStation)) {
            patience.stop(); starting = ""; startingName = ""; failedStation = ""; failedName = "";
        } else if (starting !== "" && !j.playing && Date.now() - startedAt > Sizes.startGrace) {
            failStart();
        }
    }

    Component.onCompleted: { read(); nearby.running = true; }
    // Play is detached so it can outlive the window. Clear an unanswered
    // request, including a stream that never reached playback.
    Timer {
        id: patience
        interval: 15000
        onTriggered: store.failStart()
    }
    Timer { interval: Sizes.every; running: true; repeat: true; onTriggered: store.read() }
    Timer { id: again; interval: 600; onTriggered: store.read() }

    Process {
        id: reading
        command: ["takumi", "radio", "now"]
        stdout: StdioCollector {
            onStreamFinished: {
                let j = null;
                try { j = JSON.parse(text); } catch (e) { return; }
                store.playback(j);
            }
        }
    }
    Process {
        id: nearby
        command: ["takumi", "radio", "near", "--json"]
        stdout: StdioCollector { id: nearResult }
        onExited: code => {
            let stations = null;
            try { if (code === 0) stations = JSON.parse(nearResult.text); } catch (e) {}
            store.nearFailed = !Array.isArray(stations);
            if (!store.nearFailed) store.near = stations;
        }
    }
    Process {
        id: finder
        stdout: StdioCollector { id: result }
        onExited: code => store.finishSearch(code, result.text)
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
