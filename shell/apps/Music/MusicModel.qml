// What Music knows: the library (`takumi music list --json`, read when the window opens and when asked: albums,
// their songs and pictures) and what plays (`takumi music now`, every second: the song, where it is, what comes
// next). Every change is a `takumi music` command. See docs/music.md.
import QtQuick
import Quickshell
import Quickshell.Io
import "../Look"

Item {
    id: store
    visible: false

    property var albums: []
    property int songs: 0
    property int seconds: 0
    property string root: ""
    property string last: ""           // the album played last, by its id (takumi music list --json)
    property bool reading: true        // the library is being read
    property bool libraryFailed: false
    property var upcoming: []
    property var now: ({ playing: false })
    readonly property bool playing: now.playing === true
    readonly property var song: playing ? now.song : null
    // On the last song of what plays: Next has nowhere to go.
    readonly property bool lastSong: playing && (now.place ?? 0) >= (now.count ?? 0) - 1
    // Offered when nothing plays: the album played last, else the newest one added.
    readonly property var again: {
        if (albums.length === 0) return null;
        const kept = albums.find(a => a.id === last);
        return kept ?? albums.reduce((best, a) => (a.added ?? 0) > (best.added ?? 0) ? a : best, albums[0]);
    }

    // What plays now is what plays last, for when it stops.
    onSongChanged: if (song && song.k) last = song.k
    function read() { if (!asking.running) asking.running = true; }
    // quiet: read again without saying so, as while the library is empty.
    function look(quiet) { if (!quiet) reading = true; if (!library.running) library.running = true; }
    function act(words) { Quickshell.execDetached(["takumi", "music"].concat(words)); refreshSoon.restart(); }
    function openDeck() { Quickshell.execDetached(["takumi", "audio", "open"]); }
    function playAlbum(id, from) { act(["play", "--album", id, "--from", String(from || 0)]); }
    function shuffleAlbum(id) { act(["play", "--shuffle", "--album", id]); }
    // 4:05, or 1:02:09 past an hour.
    function clock(s) {
        s = Math.max(0, Math.floor(s || 0));
        const h = Math.floor(s / 3600), m = Math.floor(s % 3600 / 60), r = String(s % 60).padStart(2, "0");
        return h > 0 ? h + ":" + String(m).padStart(2, "0") + ":" + r : m + ":" + r;
    }
    // 41 min, or 2 h 14 min.
    function span(s) {
        const minutes = Math.round(s / 60);
        const h = Math.floor(minutes / 60), m = minutes % 60;
        return h > 0 ? Words.tr("{h} h {m} min", { h: h, m: m }) : Words.tr("{m} min", { m: m });
    }

    function finishLibrary(code, text) {
        let j = null;
        try { if (code === 0) j = JSON.parse(text); } catch (e) {}
        libraryFailed = !j || !Array.isArray(j.albums);
        if (!libraryFailed) {
            songs = j.songs ?? 0;
            seconds = j.seconds ?? 0;
            root = j.root ?? "";
            last = j.last ?? "";
            albums = j.albums;
        }
        reading = false;
    }

    function playback(j) {
        if (!j || typeof j.playing !== "boolean" || (j.playing && !j.song)) return;
        // A progress tick must not replace queue buttons while a listener is using them.
        const next = j.playing && Array.isArray(j.next) ? j.next.slice(0, Sizes.nextShown) : [];
        if (JSON.stringify(next) !== JSON.stringify(upcoming)) upcoming = next;
        now = j;
    }

    Component.onCompleted: { read(); look(); }
    Timer { interval: Sizes.every; running: true; repeat: true; onTriggered: store.read() }
    Timer { id: refreshSoon; interval: 400; onTriggered: store.read() }
    // No songs yet: the folder is looked at again now and then, so songs copied in show without reopening.
    Timer { interval: Sizes.recheck; running: !store.reading && store.albums.length === 0; repeat: true; onTriggered: store.look(true) }

    Process {
        id: asking
        command: ["takumi", "music", "now"]
        stdout: StdioCollector {
            onStreamFinished: { try { store.playback(JSON.parse(text)); } catch (e) {} }
        }
    }
    Process {
        id: library
        command: ["takumi", "music", "list", "--json"]
        stdout: StdioCollector { id: libraryResult }
        onExited: code => store.finishLibrary(code, libraryResult.text)
    }
}
