// What Phone knows: the paired phones (takumi phone status --json), the one shown, and what it shares here; its
// conversations, its notifications and its camera, each read while its section is open; and the one verb running.
// The commands do the work (commands/phone/*, lib/phone.sh); this reads what they print. See docs/phone.md.
import QtQuick
import Quickshell
import Quickshell.Io
import "../Look"

Item {
    id: ps
    visible: false

    // --- The phone ---

    property bool loaded: false
    property var phones: []
    property string chosen: ""             // the phone shown, by id; the connected one when none was chosen
    readonly property var phone: {
        if (!phones.length) return null;
        return phones.find(p => p.id === chosen) ?? phones.find(p => p.connected) ?? phones[0];
    }
    readonly property bool paired: phones.length > 0
    readonly property bool connected: !!phone && phone.connected
    readonly property string name: phone ? phone.name : ""
    property string section: "messages"     // messages, notifications, photos, send
    property int ringAsked: 0               // takumi phone open ring: the Ring button takes the focus

    function feature(f) { return phone && phone.features ? (phone.features[f] ?? "unknown") : "unknown"; }
    function can(f) { return connected && feature(f) === "ok"; }
    // Why the phone cannot do it, in words; "" when it can.
    function why(f) {
        if (!phone) return "";
        if (!connected) return name + " is not connected. Open KDE Connect on it, on the same Wi-Fi as this computer.";
        const v = feature(f);
        if (v === "ok") return "";
        const what = { texts: "Texts", notifications: "Notifications", photos: "Browsing its photos", ring: "Ringing it",
                       send: "Sending files to it", clipboard: "Sharing the clipboard" }[f] ?? f;
        if (v === "off") return what + " is turned off for " + name + " in KDE Connect.";
        if (f === "texts") return name + " does not share its texts. On Android, open KDE Connect there and allow it to read and send SMS. An iPhone never shares its texts with a computer.";
        if (f === "notifications") return name + " does not share its notifications. On Android, allow KDE Connect to read notifications when it asks. An iPhone keeps them to itself.";
        if (f === "photos") return name + " does not open its folders here. On Android, allow KDE Connect to reach files in the phone's settings, under Apps › KDE Connect › Permissions. An iPhone does not open its folders.";
        return name + " does not offer that. Its KDE Connect app may be older than this computer's.";
    }
    function featureWord(f) { return { texts: "texts", notifications: "notifications", photos: "photos", ring: "ringing", send: "sending", clipboard: "the clipboard" }[f] ?? f; }

    function refresh() { if (!reader.running) reader.running = true; }
    Process {
        id: reader
        property var lines: []
        command: ["takumi", "phone", "status", "--json"]
        onStarted: lines = []
        stdout: SplitParser { onRead: line => reader.lines.push(line) }
        onExited: (code, st) => {
            if (code !== 0 && ps.loaded) return;
            const list = [];
            for (const l of reader.lines) { try { list.push(JSON.parse(l)); } catch (e) {} }
            const was = ps.phone ? ps.phone.id + "|" + ps.phone.connected : "";
            ps.phones = list;
            ps.loaded = true;
            const now = ps.phone ? ps.phone.id + "|" + ps.phone.connected : "";
            if (now !== was) ps.sectionOpened();
        }
    }
    Timer { interval: Sizes.poll; running: true; repeat: true; triggeredOnStart: true; onTriggered: ps.refresh() }

    // takumi phone open <section> [--to phone]: "<section> <when> [phone]".
    FileView {
        path: (Quickshell.env("XDG_RUNTIME_DIR") || (Quickshell.env("HOME") + "/.local/state/takumi")) + "/takumi-phone.section"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            const f = text().trim().split(" ");
            if (f[2]) ps.chosen = f[2];
            if (f[0] === "ring") ps.ringAsked++;
            else if (["messages", "notifications", "photos", "send"].includes(f[0])) ps.go(f[0]);
        }
    }

    function go(s) {
        if (section === s) { sectionOpened(); return; }
        section = s;
        sectionOpened();
    }
    function sectionOpened() {
        if (!connected) return;
        if (section === "messages" && can("texts")) loadThreads(threads.length === 0);
        else if (section === "notifications" && can("notifications")) loadNotes();
        else if (section === "photos" && can("photos")) loadPhotos();
        else if (section === "send") loadCopied();
    }
    function choose(id) { chosen = id; threads = []; openThread = ""; messages = []; notes = []; photos = []; picked = ({}); sectionOpened(); }
    readonly property var phoneArgs: phone ? ["--to", phone.id] : []

    // --- Running a command ---

    property Component jobs: Component { Job {} }
    function run(argv, then) {
        const j = jobs.createObject(ps, { command: argv, then: then ?? null });
        j.running = true;
        return j;
    }
    // What the last verb said, and whether it went wrong (red only then).
    property string said: ""
    property bool saidBad: false
    property string busy: ""
    function say(text, bad) { said = text; saidBad = !!bad; saidTimer.restart(); }
    Timer { id: saidTimer; interval: Sizes.saidFor; onTriggered: if (!ps.busy) ps.said = "" }
    function told(code, out, err, fallback) {
        const o = out.filter(l => l.trim()), e = err.filter(l => l.trim());
        if (code === 0) return o.length ? o[o.length - 1] : fallback;
        return e.length ? e[e.length - 1] : o.length ? o[o.length - 1] : fallback;
    }
    // act <doing> <argv> <then>: one verb at a time, said while it runs.
    function act(doing, argv, then) {
        if (busy) { say("One thing at a time: " + busy.replace(/…$/, "").toLowerCase() + " first"); return; }
        busy = doing; said = doing; saidBad = false; saidTimer.stop();
        run(argv, (code, out, err) => { busy = ""; if (then) then(code, out, err); else say(told(code, out, err, "Done"), code !== 0); });
    }

    function ring() {
        if (!can("ring")) { say(why("ring")); return; }
        act("Ringing " + name + "…", ["takumi", "phone", "ring"].concat(phoneArgs), (code, out, err) => {
            if (code === 0) say(name + " is ringing, even on silent. Stop it on the phone");
            else say(told(code, out, err, name + " did not ring. Try once more"), true);
        });
    }
    function setBoth(on) {
        act(on ? "Sharing the clipboard…" : "Keeping copies here…", ["takumi", "phone", "clipboard"].concat(phoneArgs, ["both-ways", on ? "on" : "off"]),
            (code, out, err) => { say(told(code, out, err, ""), code !== 0); refresh(); });
    }
    function sendClipboard() {
        act("Sending the clipboard…", ["takumi", "phone", "clipboard"].concat(phoneArgs), (code, out, err) => say(told(code, out, err, "Sent"), code !== 0));
    }
    function turnOn(f) {
        act("Turning on " + featureWord(f) + "…", ["takumi", "phone", "feature", f, "on"].concat(phoneArgs), (code, out, err) => {
            say(code === 0 ? "Turned on " + featureWord(f) + " for " + name : told(code, out, err, "KDE Connect did not answer"), code !== 0);
            refresh();
        });
    }
    function forget() {
        act("Forgetting " + name + "…", ["takumi", "phone", "forget"].concat(phoneArgs), (code, out, err) => {
            say(told(code, out, err, "Forgot " + name), code !== 0);
            chosen = "";
            refresh();
        });
    }

    // --- Texts ---

    property var threads: []               // {thread, who, last, time, mine, read, failed, attachments}
    property string threadsState: ""       // "", loading, ok, failed
    property string openThread: ""
    readonly property var current: threads.find(t => String(t.thread) === openThread) ?? null
    property var messages: []              // the open conversation: {uid, body, time, mine, failed, from, attachments}
    property bool messagesLoading: false
    property string sending: ""            // the answer on its way

    function loadThreads(fresh) {
        if (threadsJob) return;
        if (!threads.length) threadsState = "loading";
        threadsJob = run(["takumi", "phone", "texts", "--json"].concat(fresh ? ["--refresh"] : [], phoneArgs), (code, out, err) => {
            threadsJob = null;
            if (code !== 0) { threadsState = threads.length ? "ok" : "failed"; threadsWhy = told(code, out, err, name + " did not answer"); return; }
            const list = [];
            for (const l of out) { try { list.push(JSON.parse(l)); } catch (e) {} }
            threads = list;
            threadsState = "ok";
            if (!openThread && list.length) openThread = String(list[0].thread);
            if (openThread) loadMessages();
        });
    }
    property var threadsJob: null
    property string threadsWhy: ""
    function openConversation(t) {
        if (String(t) === openThread) return;
        openThread = String(t);
        messages = [];
        loadMessages();
    }
    property var messagesJob: null
    function loadMessages() {
        if (!openThread || messagesJob) return;
        messagesLoading = messages.length === 0;
        const want = openThread;
        messagesJob = run(["takumi", "phone", "texts", "--json", want].concat(phoneArgs), (code, out, err) => {
            messagesJob = null;
            messagesLoading = false;
            if (want !== openThread || code !== 0) return;
            const list = [];
            for (const l of out) { try { list.push(JSON.parse(l)); } catch (e) {} }
            // A text just sent stays shown until the phone's own copy of it arrives.
            if (sending && list.some(m => m.mine && m.body === sending)) sending = "";
            messages = list;
        });
    }
    function reply(text) {
        const t = text.trim();
        if (!t || !openThread) return false;
        if (busy) { say("One thing at a time: " + busy.replace(/…$/, "").toLowerCase() + " first"); return false; }
        sending = t;
        act("Sending…", ["takumi", "phone", "reply", openThread, t].concat(phoneArgs), (code, out, err) => {
            if (code === 0) { say("Sent from " + name); loadMessages(); loadThreads(false); }
            else { sending = ""; say(told(code, out, err, name + " did not take the text. Try once more"), true); }
        });
        return true;
    }
    Timer {
        interval: Sizes.pollOpen; repeat: true
        running: ps.section === "messages" && ps.can("texts") && ps.openThread !== ""
        onTriggered: ps.loadMessages()
    }
    Timer {
        interval: Sizes.poll * 3; repeat: true
        running: ps.section === "messages" && ps.can("texts")
        onTriggered: ps.loadThreads(false)
    }

    // --- Notifications ---

    property var notes: []                 // {id, app, title, text, dismissable}
    property string notesState: ""
    property var notesJob: null
    function loadNotes() {
        if (notesJob) return;
        if (!notes.length) notesState = "loading";
        notesJob = run(["takumi", "phone", "notifications", "--json"].concat(phoneArgs), (code, out, err) => {
            notesJob = null;
            if (code !== 0) { notesState = notes.length ? "ok" : "failed"; return; }
            const list = [];
            for (const l of out) { try { list.push(JSON.parse(l)); } catch (e) {} }
            notes = list;
            notesState = "ok";
        });
    }
    function dismiss(id) {
        // Gone from the list at once; the phone is told, and the next read says if it kept it.
        notes = notes.filter(n => n.id !== id);
        run(["takumi", "phone", "notifications", "--dismiss", id].concat(phoneArgs), (code, out, err) => { if (code !== 0) { say(told(code, out, err, "The phone kept it"), true); loadNotes(); } });
    }
    function dismissAll() {
        act("Dismissing…", ["takumi", "phone", "notifications", "--dismiss-all"].concat(phoneArgs), (code, out, err) => { say(told(code, out, err, "Dismissed"), code !== 0); loadNotes(); });
    }
    Timer {
        interval: Sizes.pollOpen; repeat: true
        running: ps.can("notifications")
        onTriggered: ps.loadNotes()
    }

    // --- Photos ---

    property var photos: []                // {path, name, time, size, video}
    property string photosState: ""        // "", loading, ok, failed, sshfs
    property string photosWhy: ""
    property int shown: Sizes.pageSize
    property var picked: ({})              // path -> true
    readonly property int pickedCount: Object.keys(picked).length
    property var photosJob: null
    function loadPhotos() {
        if (photosJob) return;
        if (!photos.length) photosState = "loading";
        photosJob = run(["takumi", "phone", "photos", "--json"].concat(phoneArgs), (code, out, err) => {
            photosJob = null;
            if (code === 5) { photosState = "sshfs"; return; }
            if (code !== 0) { photosState = "failed"; photosWhy = told(code, out, err, name + " did not open its folders"); return; }
            const list = [];
            for (const l of out) { try { list.push(JSON.parse(l)); } catch (e) {} }
            photos = list;
            photosState = "ok";
            const keep = {};
            for (const p of list) if (picked[p.path]) keep[p.path] = true;
            picked = keep;
        });
    }
    function pick(path) {
        const next = Object.assign({}, picked);
        if (next[path]) delete next[path]; else next[path] = true;
        picked = next;
    }
    function copyPicked() {
        const files = photos.filter(p => picked[p.path]).map(p => p.path);
        if (!files.length) return;
        act("Copying " + (files.length === 1 ? "1 photo" : files.length + " photos") + "…", ["takumi", "phone", "copy"].concat(files, phoneArgs), (code, out, err) => {
            const n = out.filter(l => l.trim()).length;
            if (code === 0) { say("Copied " + (n === 1 ? "1" : n) + " to Pictures › " + name + ". Nothing there was replaced"); picked = ({}); }
            else say(told(code, out, err, "Some did not copy. Is " + name + " still connected?"), true);
        });
    }

    // --- Sending ---

    property var copied: []                // the files copied in Files
    function loadCopied() {
        run(["takumi", "phone", "send", "--copied"], (code, out, err) => { copied = code === 0 ? out.filter(l => l.trim()) : []; });
    }
    function sendFiles(files) {
        const list = files.filter(f => f);
        if (!list.length) return;
        const n = list.length === 1 ? list[0].split("/").pop() : list.length + " files";
        act("Sending " + n + "…", ["takumi", "phone", "send"].concat(phoneArgs, list), (code, out, err) => say(told(code, out, err, "Sent"), code !== 0));
    }
    function sendCopied() {
        act("Sending what you copied…", ["takumi", "phone", "send"].concat(phoneArgs), (code, out, err) => say(told(code, out, err, "Sent"), code !== 0));
    }
    function chooseFiles() {
        run(["zenity", "--file-selection", "--multiple", "--separator=\n", "--title=Send to " + name], (code, out, err) => {
            if (code === 0) sendFiles(out.filter(l => l.trim()));
        });
    }

    // --- Words ---

    function ago(epoch) {
        if (!epoch) return "";
        const d = new Date(epoch * 1000), now = new Date();
        const start = x => new Date(x.getFullYear(), x.getMonth(), x.getDate()).getTime();
        const days = Math.round((start(now) - start(d)) / 86400000);
        if (days === 0) return Style.formatTime(d);
        if (days === 1) return "Yesterday";
        if (days > 1 && days < 7) return Qt.locale().dayName(d.getDay(), Locale.ShortFormat);
        return Qt.formatDate(d, d.getFullYear() === now.getFullYear() ? "d MMM" : "d MMM yyyy");
    }
    function bytesWord(b) {
        if (b >= 1e9) return (b / 1e9).toFixed(1) + " GB";
        if (b >= 1e6) return (b / 1e6).toFixed(b < 1e7 ? 1 : 0) + " MB";
        return Math.max(1, Math.round(b / 1e3)) + " kB";
    }
}
