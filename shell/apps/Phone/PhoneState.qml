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
    property bool daemonDown: false         // KDE Connect is set up here but not running (takumi phone status: {"daemon":"down"})
    property var phones: []
    property string chosen: ""             // the phone shown, by id; the connected one when none was chosen
    readonly property var phone: {
        if (!phones.length) return null;
        return phones.find(p => p.id === chosen) ?? phones.find(p => p.connected) ?? phones[0];
    }
    readonly property bool paired: phones.length > 0
    readonly property bool connected: !!phone && phone.connected
    readonly property string name: phone ? phone.name : ""
    property string section: "messages"     // messages, notifications, photos, send, phone
    // The phone at the bar's end, of real readings only: "Pixel 8 · 82%". Not connected, nothing: the page says so, and
    // once is enough.
    readonly property bool low: connected && phone.charge !== null && phone.charge !== undefined && phone.charge <= Sizes.low && !phone.charging
    readonly property int unread: threads.filter(t => !t.read && !t.mine).length
    readonly property string sentence: {
        if (!phone || !connected) return "";
        const parts = [name];
        if (phone.charge !== null && phone.charge !== undefined) parts.push(Words.percent(phone.charge));
        return parts.join(" · ");
    }
    property int ringAsked: 0               // takumi phone open ring: the Ring button takes the focus

    function feature(f) { return phone && phone.features ? (phone.features[f] ?? "unknown") : "unknown"; }
    function can(f) { return connected && feature(f) === "ok"; }
    // Why the phone cannot do it, in words; "" when it can.
    function why(f) {
        if (!phone) return "";
        const a = { name: name };
        // The page's title already says it is not connected: this is only the fix.
        if (!connected) return Words.tr("Open KDE Connect on it, on the same Wi-Fi as this computer.");
        const v = feature(f);
        if (v === "ok") return "";
        if (v === "off") return ({
            texts: Words.tr("Texts is turned off for {name} in KDE Connect.", a),
            notifications: Words.tr("Notifications is turned off for {name} in KDE Connect.", a),
            photos: Words.tr("Browsing its photos is turned off for {name} in KDE Connect.", a),
            ring: Words.tr("Ringing it is turned off for {name} in KDE Connect.", a),
            send: Words.tr("Sending files to it is turned off for {name} in KDE Connect.", a),
            clipboard: Words.tr("Sharing the clipboard is turned off for {name} in KDE Connect.", a) })[f] ?? Words.tr("{what} is turned off for {name} in KDE Connect.", { what: f, name: name });
        if (f === "texts") return Words.tr("{name} does not share its texts. On Android, open KDE Connect there and allow it to read and send SMS. An iPhone never shares its texts with a computer.", a);
        if (f === "notifications") return Words.tr("{name} does not share its notifications. On Android, allow KDE Connect to read notifications when it asks. An iPhone keeps them to itself.", a);
        if (f === "photos") return Words.tr("{name} does not open its folders here. On Android, allow KDE Connect to reach files in the phone’s settings, under Apps › KDE Connect › Permissions. An iPhone does not open its folders.", a);
        return Words.tr("{name} does not offer that. Its KDE Connect app may be older than this computer’s.", a);
    }
    // Turning a feature on, while it runs and once it is on: whole sentences, so each language says them its way.
    function turningOn(f) {
        return ({ texts: Words.tr("Turning on texts…"), notifications: Words.tr("Turning on notifications…"), photos: Words.tr("Turning on photos…"),
                  ring: Words.tr("Turning on ringing…"), send: Words.tr("Turning on sending…"), clipboard: Words.tr("Turning on the clipboard…") })[f]
            ?? Words.tr("Turning on {what}…", { what: f });
    }
    function turnedOn(f) {
        const a = { name: name };
        return ({ texts: Words.tr("Turned on texts for {name}", a), notifications: Words.tr("Turned on notifications for {name}", a),
                  photos: Words.tr("Turned on photos for {name}", a), ring: Words.tr("Turned on ringing for {name}", a),
                  send: Words.tr("Turned on sending for {name}", a), clipboard: Words.tr("Turned on the clipboard for {name}", a) })[f]
            ?? Words.tr("Turned on {what} for {name}", { what: f, name: name });
    }
    // "One thing at a time: ringing pixel first": what runs, lowercased in English only (German nouns keep their capital).
    function oneAtATime() {
        const doing = busy.replace(/…$/, "");
        return Words.tr("One thing at a time: {doing} first", { doing: Words.code === "" ? doing.toLowerCase() : doing });
    }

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
            ps.daemonDown = list.some(p => p.daemon === "down");
            const paired = list.filter(p => !!p.id);
            if (JSON.stringify(ps.phones) !== JSON.stringify(paired)) ps.phones = paired;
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
            if (f[2]) ps.choose(f[2]);
            if (f[0] === "ring") { ps.go("phone"); ps.ringAsked++; }
            else if (["messages", "notifications", "photos", "send", "phone"].includes(f[0])) ps.go(f[0]);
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
    function choose(id) { chosen = id; sectionOpened(); }

    // A device can also change through IPC or automatic fallback after disconnect.
    // Old reads may finish later, even after switching back to the original phone.
    readonly property string deviceId: phone ? phone.id : ""
    property int generation: 0
    onDeviceIdChanged: resetDevice()
    function resetDevice() {
        generation++;
        threadsJob = messagesJob = notesJob = photosJob = null;
        threadsState = notesState = photosState = "";
        threadsWhy = messagesWhy = photosWhy = "";
        threads = []; openThread = ""; messages = []; messagesLoading = false;
        drafts = ({}); pending = ({});
        notes = []; photos = []; picked = ({}); shown = Sizes.pageSize;
        said = "";
    }
    function readDevice(argv, then) {
        const started = generation;
        return run(argv, (code, out, err) => {
            if (started === generation) then(code, out, err);
        });
    }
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
    property string working: ""            // what the window itself is doing (installing sshfs), said before the rest
    readonly property string saying: working || said
    function say(text, bad) { said = text; saidBad = !!bad; saidTimer.restart(); }
    Timer { id: saidTimer; interval: Sizes.saidFor; onTriggered: if (!ps.busy) ps.said = "" }
    function told(code, out, err, fallback) {
        const o = out.filter(l => l.trim()), e = err.filter(l => l.trim());
        if (code === 0) return o.length ? o[o.length - 1] : fallback;
        return e.length ? e[e.length - 1] : o.length ? o[o.length - 1] : fallback;
    }
    // act <doing> <argv> <then>: one verb at a time, said while it runs.
    function act(doing, argv, then) {
        if (busy) { say(oneAtATime()); return; }
        busy = doing; said = doing; saidBad = false; saidTimer.stop();
        const started = generation;
        run(argv, (code, out, err) => {
            busy = "";
            if (started !== generation) return;
            if (then) then(code, out, err);
            else say(told(code, out, err, Words.tr("Done")), code !== 0);
        });
    }

    function ring() {
        if (!can("ring")) { say(why("ring")); return; }
        act(Words.tr("Ringing {name}…", { name: name }), ["takumi", "phone", "ring"].concat(phoneArgs), (code, out, err) => {
            if (code === 0) say(Words.tr("{name} is ringing, even on silent. Stop it on the phone", { name: name }));
            else say(told(code, out, err, Words.tr("{name} did not ring. Try once more", { name: name })), true);
        });
    }
    function setBoth(on) {
        act(on ? Words.tr("Sharing the clipboard…") : Words.tr("Keeping copies here…"), ["takumi", "phone", "clipboard"].concat(phoneArgs, ["both-ways", on ? "on" : "off"]),
            (code, out, err) => { say(told(code, out, err, ""), code !== 0); refresh(); });
    }
    function sendClipboard() {
        act(Words.tr("Sending the clipboard…"), ["takumi", "phone", "clipboard"].concat(phoneArgs), (code, out, err) => say(told(code, out, err, Words.tr("Sent")), code !== 0));
    }
    function turnOn(f) {
        act(turningOn(f), ["takumi", "phone", "feature", f, "on"].concat(phoneArgs), (code, out, err) => {
            say(code === 0 ? turnedOn(f) : told(code, out, err, Words.tr("KDE Connect did not answer")), code !== 0);
            refresh();
        });
    }
    // KDE Connect runs in its own user service; starting it is all "Start it" does, then the phone is read again.
    function startDaemon() {
        act(Words.tr("Starting KDE Connect…"), ["systemctl", "--user", "start", "takumi-phone.service"], (code, out, err) => {
            if (code !== 0) say(told(code, out, err, Words.tr("KDE Connect did not start")), true);
            else say(Words.tr("KDE Connect is running"));
            refresh();
        });
    }
    function forget() {
        act(Words.tr("Forgetting {name}…", { name: name }), ["takumi", "phone", "forget"].concat(phoneArgs), (code, out, err) => {
            say(told(code, out, err, Words.tr("Forgot {name}", { name: name })), code !== 0);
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
    property string messagesWhy: ""          // why the open conversation could not be read; "" once it is
    property var drafts: ({})
    property var pending: ({})
    readonly property string sending: pending[openThread] ?? ""
    function saveDraft(id, text) {
        if (id) drafts = Object.assign({}, drafts, { [id]: text });
    }

    function loadThreads(fresh) {
        if (threadsJob) return;
        if (!threads.length) threadsState = "loading";
        threadsJob = readDevice(["takumi", "phone", "texts", "--json"].concat(fresh ? ["--refresh"] : [], phoneArgs), (code, out, err) => {
            threadsJob = null;
            if (code !== 0) { threadsState = threads.length ? "ok" : "failed"; threadsWhy = told(code, out, err, Words.tr("{name} did not answer", { name: name })); return; }
            const list = [];
            for (const l of out) { try { list.push(JSON.parse(l)); } catch (e) {} }
            if (JSON.stringify(threads) !== JSON.stringify(list)) threads = list;
            threadsState = "ok";
            if (!current) openConversation(list.length ? list[0].thread : "");
            else loadMessages();
        });
    }
    property var threadsJob: null
    property string threadsWhy: ""
    function openConversation(t) {
        if (String(t) === openThread) return;
        openThread = String(t);
        messages = []; messagesWhy = "";
        loadMessages();
    }
    property var messagesJob: null
    function loadMessages() {
        if (!openThread || messagesJob) return;
        messagesLoading = messages.length === 0;
        const want = openThread;
        messagesJob = readDevice(["takumi", "phone", "texts", "--json", want].concat(phoneArgs), (code, out, err) => {
            messagesJob = null;
            messagesLoading = false;
            if (want !== openThread) { loadMessages(); return; }
            if (code !== 0) { if (!messages.length) messagesWhy = told(code, out, err, Words.tr("{name} did not answer", { name: name })); return; }
            messagesWhy = "";
            const list = [];
            for (const l of out) { try { list.push(JSON.parse(l)); } catch (e) {} }
            // A text just sent stays shown until the phone's own copy of it arrives.
            if (sending && list.some(m => m.mine && m.body === sending)) pending = Object.assign({}, pending, { [want]: "" });
            if (JSON.stringify(messages) !== JSON.stringify(list)) messages = list;
        });
    }
    function reply(text) {
        const t = text.trim();
        if (!t || !current || !can("texts") || drafts[openThread] !== text) return false;
        if (busy) { say(oneAtATime()); return false; }
        const id = openThread, started = generation;
        pending = Object.assign({}, pending, { [id]: t });
        act(Words.tr("Sending…"), ["takumi", "phone", "reply", id, t].concat(phoneArgs), (code, out, err) => {
            if (started !== generation) return;
            if (code === 0) {
                if (drafts[id] === text) saveDraft(id, "");
                say(Words.tr("Sent from {name}", { name: name }));
                loadMessages();
                loadThreads(false);
            } else {
                pending = Object.assign({}, pending, { [id]: "" });
                say(told(code, out, err, Words.tr("{name} did not take the text. Try once more", { name: name })), true);
            }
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
        notesJob = readDevice(["takumi", "phone", "notifications", "--json"].concat(phoneArgs), (code, out, err) => {
            notesJob = null;
            if (code !== 0) { notesState = notes.length ? "ok" : "failed"; return; }
            const list = [];
            for (const l of out) { try { list.push(JSON.parse(l)); } catch (e) {} }
            if (JSON.stringify(notes) !== JSON.stringify(list)) notes = list;
            notesState = "ok";
        });
    }
    function dismiss(id) {
        // Gone from the list at once; the phone is told, and the next read says if it kept it.
        notes = notes.filter(n => n.id !== id);
        readDevice(["takumi", "phone", "notifications", "--dismiss", id].concat(phoneArgs), (code, out, err) => { if (code !== 0) { say(told(code, out, err, Words.tr("The phone kept it")), true); loadNotes(); } });
    }
    function dismissAll() {
        act(Words.tr("Dismissing…"), ["takumi", "phone", "notifications", "--dismiss-all"].concat(phoneArgs), (code, out, err) => { say(told(code, out, err, Words.tr("Dismissed")), code !== 0); loadNotes(); });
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
        photosJob = readDevice(["takumi", "phone", "photos", "--json"].concat(phoneArgs), (code, out, err) => {
            photosJob = null;
            if (code === 5) { photosState = "sshfs"; return; }
            if (code !== 0) { photosState = "failed"; photosWhy = told(code, out, err, Words.tr("{name} did not open its folders", { name: name })); return; }
            const list = [];
            for (const l of out) { try { list.push(JSON.parse(l)); } catch (e) {} }
            if (JSON.stringify(photos) !== JSON.stringify(list)) photos = list;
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
        act(Words.n(files.length, "Copying {n} photo…", "Copying {n} photos…"), ["takumi", "phone", "copy"].concat(files, phoneArgs), (code, out, err) => {
            const n = out.filter(l => l.trim()).length;
            if (code === 0) { say(Words.tr("Copied {n} to Pictures › {name}. Nothing there was replaced", { n: n, name: name })); picked = ({}); }
            else say(told(code, out, err, Words.tr("Some did not copy. Is {name} still connected?", { name: name })), true);
        });
    }

    // --- Sending ---

    property var copied: []                // the files copied in Files
    function loadCopied() {
        run(["takumi", "phone", "send", "--copied"], (code, out, err) => { copied = code === 0 ? out.filter(l => l.trim()) : []; });
    }
    function sendFiles(files) {
        if (!can("send")) return;
        const list = files.filter(f => f);
        if (!list.length) return;
        const doing = list.length === 1 ? Words.tr("Sending {name}…", { name: list[0].split("/").pop() }) : Words.n(list.length, "Sending {n} file…", "Sending {n} files…");
        act(doing, ["takumi", "phone", "send"].concat(phoneArgs, list), (code, out, err) => say(told(code, out, err, Words.tr("Sent")), code !== 0));
    }
    function sendCopied() {
        // Only the files shown here. The clipboard may since have changed.
        sendFiles(copied);
    }
    function chooseFiles() {
        readDevice(["takumi", "files", "choose", "--several", "--title", Words.tr("Send to {name}", { name: name })], (code, out, err) => {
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
        if (days === 1) return Words.tr("Yesterday");
        if (days > 1 && days < 7) return Words.locale.dayName(d.getDay(), Locale.ShortFormat);
        return Words.date(d, d.getFullYear() === now.getFullYear() ? "d MMM" : "d MMM yyyy");
    }
    function bytesWord(b) {
        if (b >= 1e9) return Words.tr("{n} GB", { n: Words.figure(b / 1e9, 1) });
        if (b >= 1e6) return Words.tr("{n} MB", { n: Words.figure(b / 1e6, b < 1e7 ? 1 : 0) });
        return Math.max(1, Math.round(b / 1e3)) + " " + Words.tr("KB");
    }
}
