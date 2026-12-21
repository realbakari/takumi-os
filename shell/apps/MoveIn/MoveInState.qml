// What Move in knows and does. The takumi movein commands do the work (lib/movein.sh, docs/movein.md); this
// runs them, reads their JSON lines and holds the answers for the pages.
import QtQuick
import Quickshell
import Quickshell.Io
import "../Look"

Item {
    id: move

    // where → network, drive or cloud → whose (more than one account) → what → browser, wifi, apps → bring → done
    property string page: "where"
    property string way: ""               // network, drive, cloud, or resume
    readonly property int step: page === "where" || page === "network" || page === "drive" || page === "cloud" || page === "whose" ? 0
        : page === "bring" || page === "done" ? 2 : 1

    function lines(text) {
        return text.split("\n").filter(l => l.trim() !== "").map(l => { try { return JSON.parse(l); } catch (e) { return null; } }).filter(x => x);
    }
    // "41.2" and "GB": decimal, as Files says it. Under 10 a decimal, else whole.
    function human(b) {
        const units = [[1e12, Words.tr("TB")], [1e9, Words.tr("GB")], [1e6, Words.tr("MB")], [1e3, Words.tr("kB")]];
        for (const u of units) if (b >= u[0]) { const x = b / u[0]; return [x < 10 ? x.toFixed(1).replace(/\.0$/, "") : String(Math.round(x)), u[1]]; }
        return [String(Math.max(0, Math.round(b))), Words.n(Math.round(b), "byte", "bytes")];
    }
    function humanText(b) { const h = human(b); return h[0] + " " + h[1]; }
    function count(n) { return Number(n).toLocaleString(Qt.locale(), "f", 0); }

    // --- Where: the places this computer can read now (takumi movein find), read again while the page is open,
    // since a drive can be plugged in at any moment. ---
    property var places: []
    property real free: 0
    property bool placesRead: false
    readonly property var drives: places.filter(p => p.kind === "drive")
    readonly property var clouds: places.filter(p => p.kind === "cloud")
    readonly property var shares: places.filter(p => p.kind === "network")
    readonly property var nearby: places.filter(p => p.kind === "nearby")
    Process {
        id: findProc
        command: ["takumi", "movein", "find"]
        stdout: StdioCollector {
            onStreamFinished: {
                const all = move.lines(this.text);
                const f = all.find(p => p.kind === "free");
                if (f) move.free = f.bytes;
                move.places = all.filter(p => p.kind !== "free");
                move.placesRead = true;
            }
        }
    }
    Timer {
        interval: 4000; repeat: true; triggeredOnStart: true
        running: move.page === "where" || move.page === "network" || move.page === "drive" || move.page === "cloud"
        onTriggered: if (!findProc.running) findProc.running = true
    }

    // The last move, when one stopped before the end: the first page offers to carry on.
    property var last: ({})
    readonly property bool canResume: (last.status === "stopped" || last.status === "full" || last.status === "failed") && !(last.running ?? false)
    Process {
        id: statusProc
        running: true
        command: ["takumi", "movein", "status"]
        stdout: StdioCollector { onStreamFinished: { try { move.last = JSON.parse(this.text) || {}; } catch (e) { move.last = {}; } } }
    }

    // --- Reaching a place: a drive opened (a locked one with its password), or a computer's shared folder. ---
    property string placeLabel: ""
    property string root: ""
    property string reaching: ""          // the id being opened
    property string reachError: ""
    property bool reachWrong: false       // the password was not right: the field says so
    property bool reachFailed: false
    property string pending: ""
    // Back cancels what the page started: opening a place, reading it, and the apps still waiting to be got.
    // A process stopped here may still answer; its ticket is then old and the answer is dropped, so it never
    // pulls the window to a page you left. The app being got when Back is pressed finishes (Flatpak is not
    // stopped half way); the others are not started.
    property int ticket: 0
    function cancel() {
        ticket++;
        pending = ""; reaching = ""; looking = false; reachError = "";
        if (reachProc.running) reachProc.running = false;
        if (lookProc.running) lookProc.running = false;
        dropWaiting();
    }
    // dropWaiting: Back from Apps, a page under What: only the apps not yet started; the folders What is still
    // measuring go on being measured.
    function dropWaiting() {
        const g = Object.assign({}, getting);
        for (const a of getQueue) if (g[a.here] === "waiting") delete g[a.here];
        getQueue = []; getting = g;
    }
    function reach(place, user, password) {
        reachError = ""; reachWrong = false; reachFailed = false;
        placeLabel = place.label;
        if (place.path && place.state === "open") { open(place.path); return; }
        reaching = place.id;
        pending = (password || "") + "\n";
        reachProc.ticket = ticket;
        reachProc.command = ["takumi", "movein", "reach", place.kind === "nearby" || place.kind === "network" || place.kind === "computer" ? (place.host || place.id) : place.id]
            .concat(user ? [user] : []);
        reachProc.running = true;
    }
    Process {
        id: reachProc
        stdinEnabled: true
        property string said: ""
        property int ticket: -1
        onStarted: { reachProc.write(move.pending); move.pending = ""; }
        stdout: SplitParser { onRead: line => { if (line.trim() !== "") reachProc.said = line.trim(); } }
        onExited: (code, status) => {
            if (reachProc.ticket !== move.ticket) { reachProc.said = ""; return; }
            move.pending = "";
            move.reaching = "";
            if (code === 0 && reachProc.said !== "") move.open(reachProc.said);
            else {
                // 4: a wrong password, and 1 or 6, it cannot be read: failures, in red. 5: the computer or the
                // drive is not there, which waits on you to wake it or plug it in: amber.
                move.reachFailed = code !== 5 && code !== 3;
                move.reachWrong = code === 4;
                move.reachError = reachProc.said || Words.tr("It could not be opened");
            }
            reachProc.said = "";
        }
    }

    // --- Whose files, and what is there (takumi movein look). ---
    property var homes: []
    property var home: ({})
    property var folders: []              // {what, label, dest, bytes, on}
    property var browserFound: []
    property var wifiFound: ({ count: 0, ready: 0 })
    property string wallpaper: ""
    property bool wantWallpaper: true
    property var appsFound: ({ count: 0, matched: 0 })
    property bool looking: false
    function open(path) {
        root = path; homes = []; home = {};
        startLook(path, false);
    }
    function chooseHome(h) { home = h; startLook(h.path, true); }
    function startLook(path, asHome) {
        folders = []; browserFound = []; wifiFound = { count: 0, ready: 0 }; wallpaper = ""; appsFound = { count: 0, matched: 0 };
        apps = []; others = []; appsHelp = null; appsRead = false; getting = {};
        nets = []; wifiHelp = null; wifiResults = {}; wifiRead = false; prepared = null; forgot = false; browserRead = false; bringArgs = [];
        looking = true;
        lookProc.ticket = ticket;
        lookProc.command = ["takumi", "movein", "look", path].concat(asHome ? ["--home"] : []);
        lookProc.running = true;
    }
    Process {
        id: lookProc
        property int ticket: -1
        stdout: SplitParser {
            onRead: line => {
                if (lookProc.ticket !== move.ticket) return;
                let o; try { o = JSON.parse(line); } catch (e) { return; }
                if (o.kind === "home") move.homes = move.homes.concat([o]);
                else if (o.kind === "about") { move.home = o; move.free = o.free || move.free; move.page = "what"; }
                else if (o.kind === "browser") move.browserFound = move.browserFound.concat([o]);
                else if (o.kind === "wifi") move.wifiFound = o;
                else if (o.kind === "wallpaper") move.wallpaper = o.path;
                else if (o.kind === "apps") move.appsFound = o;
                else if (o.kind === "folder") {
                    const at = move.folders.findIndex(f => f.what === o.what);
                    if (at < 0) { o.on = true; move.folders = move.folders.concat([o]); }
                    else { const next = move.folders.slice(); o.on = next[at].on; next[at] = o; move.folders = next; }
                }
            }
        }
        onExited: (code, status) => {
            if (lookProc.ticket !== move.ticket) return;
            move.looking = false;
            if (code !== 0) { move.reachError = Words.tr("The old computer's folder could not be read"); return; }
            // A whole disk with several accounts: ask whose.
            if (move.page !== "what" && move.homes.length > 1) move.page = "whose";
            else if (move.page !== "what") move.reachError = Words.tr("Nothing to bring was found there");
        }
    }
    function toggle(what) {
        folders = folders.map(f => f.what === what ? Object.assign({}, f, { on: !f.on }) : f);
    }
    readonly property var chosen: folders.filter(f => f.on)
    readonly property bool measuring: chosen.some(f => f.bytes < 0)
    readonly property real chosenBytes: chosen.reduce((s, f) => s + Math.max(0, f.bytes), 0)
    readonly property bool fits: free <= 0 || chosenBytes <= free

    // --- Apps (takumi movein apps), and getting them (takumi app get, one after another). ---
    property var apps: []
    property var others: []
    property var appsHelp: null           // {windows, mac}: the line that lists them, when no list is there yet
    property bool appsRead: false
    property var getting: ({})            // here → "waiting", "getting", "got" or "failed"
    function loadApps() { appsRead = false; appsProc.running = true; }
    Process {
        id: appsProc
        command: ["takumi", "movein", "apps", move.home.path || ""]
        stdout: StdioCollector {
            onStreamFinished: {
                const all = move.lines(this.text);
                const help = all.find(o => o.none);
                move.appsHelp = help || null;
                move.apps = all.filter(o => o.used !== undefined);
                const o = all.find(o => o.others);
                move.others = o ? o.others : [];
                move.appsRead = true;
            }
        }
    }
    readonly property var toGet: apps.filter(a => !a.have && (a.how === "flathub" || a.how === "web") && getting[a.here] !== "got")
    function getAll() { for (const a of toGet) queue(a); }
    function queue(a) {
        if (getting[a.here] === "getting" || getting[a.here] === "waiting") return;
        const g = Object.assign({}, getting); g[a.here] = "waiting"; getting = g;
        getQueue = getQueue.concat([a]);
        nextGet();
    }
    property var getQueue: []
    function nextGet() {
        if (getProc.running || getQueue.length === 0) return;
        const a = getQueue[0]; getQueue = getQueue.slice(1);
        const g = Object.assign({}, getting); g[a.here] = "getting"; getting = g;
        getProc.app = a.here;
        getProc.command = ["takumi", "app", "get", a.what, a.here];
        getProc.running = true;
    }
    Process {
        id: getProc
        property string app: ""
        onExited: (code, status) => {
            const g = Object.assign({}, move.getting); g[getProc.app] = code === 0 ? "got" : "failed"; move.getting = g;
            move.nextGet();
        }
    }
    // A Palette row does it (a cloud folder, Steam, remote help): the Core opens on its words.
    function search(words) { Quickshell.execDetached(["qs", "-c", "takumi"].concat(["ipc", "--any-display", "call", "core", "search", words])); }

    // --- Wi-Fi (takumi movein wifi). ---
    property var nets: []
    property var wifiHelp: null
    property var wifiResults: ({})        // name → added, saved, password, work, failed
    property bool wifiRead: false
    property bool wifiAdding: false
    readonly property bool wifiAdded: Object.keys(wifiResults).length > 0
    readonly property var netsToAdd: nets.filter(n => !n.saved && n.key && n.security !== "enterprise")
    function loadWifi() { wifiRead = false; wifiResults = {}; wifiProc.command = ["takumi", "movein", "wifi", home.path || ""]; wifiProc.running = true; }
    function addWifi() { wifiAdding = true; wifiProc.command = ["takumi", "movein", "wifi", home.path || "", "--add"]; wifiProc.running = true; }
    Process {
        id: wifiProc
        stdout: StdioCollector {
            onStreamFinished: {
                const all = move.lines(this.text);
                const help = all.find(o => o.none);
                if (move.wifiAdding) {
                    const r = {};
                    for (const o of all) if (o.result) r[o.name] = o.result;
                    move.wifiResults = r;
                } else {
                    move.wifiHelp = help || null;
                    move.nets = all.filter(o => o.name !== undefined);
                }
                move.wifiAdding = false;
                move.wifiRead = true;
            }
        }
    }

    // --- Bookmarks and passwords (takumi movein browser). ---
    property var prepared: null           // {bookmarks: [...], passwords: [...]}
    property bool forgot: false
    property bool browserRead: false
    function loadBrowser() { browserRead = false; browserProc.command = ["takumi", "movein", "browser", home.path || ""]; browserProc.running = true; }
    Process {
        id: browserProc
        stdout: StdioCollector { onStreamFinished: { move.browserFound = move.lines(this.text).map(o => Object.assign({ kind: "browser" }, o)); move.browserRead = true; } }
    }
    function prepareBrowser() { prepareProc.command = ["takumi", "movein", "browser", home.path || "", "--prepare"]; prepareProc.running = true; }
    Process {
        id: prepareProc
        stdout: StdioCollector {
            onStreamFinished: {
                let p = null; try { p = JSON.parse(this.text); } catch (e) {}
                move.prepared = p || { bookmarks: [], passwords: [] };
                // The passwords file's place, ready to paste in Firefox's file window (Ctrl+L, then paste).
                if (move.prepared.passwords.length) Quickshell.execDetached(["wl-copy", move.prepared.passwords[0]]);
                Quickshell.execDetached(["firefox", "--new-window", move.prepared.passwords.length ? "about:logins" : "about:blank"]);
            }
        }
    }
    function forgetPasswords() { forgetProc.command = ["takumi", "movein", "browser", home.path || "", "--forget"]; forgetProc.running = true; }
    Process {
        id: forgetProc
        onExited: (code, status) => { move.forgot = code === 0; }
    }

    // --- Bringing it (takumi movein bring): its lines, read as they come. ---
    property string bringState: ""        // looking, copying, stopped, gone, full, done, failed
    property string stepText: ""
    property real bytesDone: 0
    property real bytesTotal: 0
    property int filesDone: 0
    property int filesTotal: 0
    property string currentFile: ""
    property string goneText: ""
    property string failText: ""          // why the copy could not go on, in takumi movein bring's words
    property real needBytes: 0
    property var summary: null
    property real startedAt: 0
    property real startedBytes: 0
    property real now: 0
    property var bringArgs: []
    function bring() {
        const kinds = chosen.map(f => f.what);
        bringArgs = ["takumi", "movein", "bring", home.path].concat(kinds).concat(wallpaper !== "" && wantWallpaper ? ["--wallpaper"] : []);
        startBring();
    }
    // The move this window started, or else the one that stopped before (takumi movein status).
    function carryOn() {
        if (bringArgs.length === 0 && last.home) {
            home = { path: last.home, name: last.place };
            placeLabel = last.place;
            bringArgs = ["takumi", "movein", "bring", last.home].concat(last.kinds || []).concat(last.wallpaper ? ["--wallpaper"] : []);
        }
        startBring();
    }
    function startBring() {
        bringState = "looking"; stepText = "Looking at what is there"; summary = null; goneText = ""; failText = "";  // words: the step as takumi movein bring says it; the page says it through Words
        bytesDone = 0; bytesTotal = 0; filesDone = 0; filesTotal = 0; currentFile = ""; startedAt = 0;
        page = "bring";
        bringProc.command = bringArgs;
        bringProc.running = true;
    }
    function stop() { stopProc.running = true; }
    Process { id: stopProc; command: ["takumi", "movein", "status", "--stop"] }
    Process {
        id: bringProc
        stdout: SplitParser {
            onRead: line => {
                const sp = line.indexOf(" "), word = sp < 0 ? line : line.slice(0, sp), rest = sp < 0 ? "" : line.slice(sp + 1);
                if (word === "step") { move.stepText = rest; if (rest === "Copying") move.bringState = "copying"; }
                else if (word === "progress") {
                    const p = rest.split(" ");
                    move.bytesDone = Number(p[0]) || 0; move.bytesTotal = Number(p[1]) || 0;
                    move.filesDone = Number(p[2]) || 0; move.filesTotal = Number(p[3]) || 0;
                    move.currentFile = p.slice(4).join(" ");
                    move.now = Date.now();
                    if (move.startedAt === 0) { move.startedAt = move.now; move.startedBytes = move.bytesDone; }
                }
                else if (word === "full") { move.needBytes = Number(rest.split(" ")[0]) || 0; move.free = Number(rest.split(" ")[1]) || move.free; move.bringState = "full"; }
                else if (word === "gone") { move.goneText = rest; move.bringState = "gone"; }
                else if (word === "failed") { move.failText = rest; move.bringState = "failed"; }
                else if (word === "stopped") move.bringState = "stopped";
                else if (word === "done") { try { move.summary = JSON.parse(rest); } catch (e) { move.summary = {}; } move.bringState = "done"; }
            }
        }
        onExited: (code, status) => {
            if (code === 0 && move.bringState === "done") { move.page = "done"; statusProc.running = true; return; }
            if (move.bringState === "gone" || move.bringState === "full") return;
            move.bringState = code === 143 || move.bringState === "stopped" ? "stopped" : "failed";
        }
    }
    readonly property real fraction: bytesTotal > 0 ? Math.min(1, bytesDone / bytesTotal) : (filesTotal > 0 ? filesDone / filesTotal : 0)
    // Time left, once there is enough to tell: the speed since this run started.
    readonly property string timeLeft: {
        const spent = (now - startedAt) / 1000, moved = bytesDone - startedBytes;
        if (bringState !== "copying" || startedAt === 0 || spent < 8 || moved <= 0) return "";
        const s = (bytesTotal - bytesDone) / (moved / spent);
        if (s < 60) return Words.tr("Less than a minute left");
        if (s < 3600) { const m = Math.round(s / 60); return Words.n(m, "About {n} minute left", "About {n} minutes left"); }
        const h = s / 3600; return Words.tr("About {n} hours left", { n: h < 10 ? h.toFixed(1) : Math.round(h) });
    }

    function openFiles() { Quickshell.execDetached(["takumi", "app", "open", "files", Quickshell.env("HOME")]); }
    function openFile(path) { Quickshell.execDetached(["xdg-open", path]); }
    readonly property string logFile: Quickshell.env("HOME") + "/.local/state/takumi/movein/bring.log"
    // A path in this home as people say it: ~/Documents.
    function tilde(path) { const h = Quickshell.env("HOME") || ""; return h !== "" && (path === h || path.startsWith(h + "/")) ? "~" + path.slice(h.length) : path; }
}
