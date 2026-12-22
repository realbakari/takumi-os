// What Drop knows: the page this computer has open (`takumi drop serve`, lib/drop.sh), said line by line: its
// address and the code for it, when it closes, what is offered, who has opened the page, each file as it goes
// to a phone and each as it arrives from one. Closing the window closes the page. See docs/drop.md.
import QtQuick
import Quickshell
import Quickshell.Io
import "../Look"

Item {
    id: store
    visible: false

    property var first: []             // the files named when the window was opened, and any offered since
    property var startedWith: []       // the files the page that is opening was started with
    property bool opened: false
    property bool closed: false
    property string trouble: ""        // why it could not open, in the command's words
    property bool shut: false          // open, but the firewall keeps phones out (you said no to letting it in)
    readonly property bool lettingIn: letter.running   // "Let phones in" is asking on the Core's card
    property bool refused: false       // asked again, and still shut
    property string url: ""
    property string address: ""
    property string into: ""
    property var code: []              // rows of "1" and "0"
    property int until: 0              // epoch seconds
    property int clock: Math.floor(Date.now() / 1000)
    readonly property int remaining: Math.max(0, until - clock)
    property var offered: []           // [{ n, name, size }]
    property var visitors: []          // [{ who, device }]
    property var going: []             // [{ who, device, n, name, sent, size, done, gone }]
    property var arrivals: []          // [{ who, device, name, got, size, path, done }]
    readonly property int taken: going.filter(g => g.done).length
    readonly property int arrived: arrivals.filter(a => a.done).length

    function size(b) {
        if (b >= 1073741824) return Words.tr("{n} GB", { n: Words.figure(b / 1073741824, b < 10737418240 ? 1 : 0) });
        if (b >= 1048576) return Words.tr("{n} MB", { n: Math.round(b / 1048576) });
        if (b >= 1024) return Words.tr("{n} KB", { n: Math.round(b / 1024) });
        return Words.n(b, "{n} byte", "{n} bytes");
    }
    function from(x) { return Words.tr("{device} at {address}", { device: x.device === "device" ? Words.tr("A device") : x.device, address: x.who }); }
    function add(files) {
        if (!files.length) return;
        first = first.concat(files.filter(f => !first.includes(f)));   // so a Drop opened again offers them too
        if (opened && !closed) Quickshell.execDetached(["takumi", "drop", "add"].concat(files));
        else if (closed || !page.running) start();
        // Still opening: what was added joins the offer once the page is open (heard, "open").
    }
    // Files picked in Takumi's file chooser (takumi files choose), offered as if let go on the window.
    function choose() { if (!chooser.running) chooser.running = true; }
    // Ask again to let phones in: the password on the Core's card (takumi drop let-in). The page stays open.
    function letIn() { if (!letter.running) { refused = false; letter.running = true; } }
    function reveal(path) { Quickshell.execDetached(["takumi", "app", "open", "files", path.replace(/\/[^\/]*$/, "")]); }
    function start() {
        // What already arrived stays listed (with Show in Files) when a Drop is opened again; only a file cut
        // off half way leaves the list.
        opened = false; closed = false; trouble = ""; shut = false; refused = false; code = []; url = ""; visitors = []; going = [];
        arrivals = arrivals.filter(a => a.done);
        offered = []; address = ""; into = ""; until = 0; clock = Math.floor(Date.now() / 1000);
        startedWith = first.slice();
        page.command = ["takumi", "drop", "serve", "--minutes", String(Sizes.minutes)].concat(first);
        page.running = true;
        slow.restart();
    }
    function heard(j) {
        if (j.event === "open") {
            url = j.url; address = j.address; into = j.into; until = j.until; code = j.code ?? []; opened = true;
            slow.stop();
            const later = first.filter(f => !startedWith.includes(f));
            if (later.length) Quickshell.execDetached(["takumi", "drop", "add"].concat(later));
        }
        else if (j.event === "shut") shut = true;
        else if (j.event === "offer") offered = j.files;
        else if (j.event === "visit") { if (!visitors.some(v => v.who === j.who)) visitors = visitors.concat([{ who: j.who, device: j.device }]); }
        else if (j.event === "taking" || j.event === "taken" || (j.event === "left" && j.n !== undefined)) {
            const list = going.slice(), at = list.findIndex(g => g.who === j.who && g.n === j.n && !g.done && !g.gone);
            const was = at >= 0 ? list[at] : { who: j.who, device: j.device, n: j.n, name: j.name, sent: 0, size: j.size ?? 0 };
            const now = Object.assign({}, was, { sent: j.event === "taken" ? j.size : (j.sent ?? was.sent), size: j.size ?? was.size, done: j.event === "taken", gone: j.event === "left" });
            if (at >= 0) list[at] = now; else list.push(now);
            going = list;
        } else if (j.event === "arriving" || j.event === "arrived" || j.event === "left") {
            const list = arrivals.slice(), at = list.findIndex(a => a.who === j.who && a.name === j.name && !a.done);
            if (j.event === "left") { if (at >= 0) list.splice(at, 1); arrivals = list; return; }
            const now = { who: j.who, device: j.device, name: j.name, got: j.event === "arrived" ? j.size : j.got, size: j.size, path: j.path ?? "", done: j.event === "arrived" };
            if (at >= 0) list[at] = now; else list.push(now);
            arrivals = list;
        } else if (j.event === "closed") closed = true;
    }

    Component.onCompleted: {
        const named = Quickshell.env("TAKUMI_DROP_FILES") || "";
        first = named.split("\n").filter(f => f !== "");
        start();
    }
    Timer { interval: 1000; running: store.opened && !store.closed; repeat: true; onTriggered: store.clock = Math.floor(Date.now() / 1000) }
    // A page that has not said its address by now will not: it is stopped, and the window says so.
    Timer {
        id: slow
        interval: Sizes.patience
        onTriggered: if (!store.opened && !store.closed) {
            store.trouble = Words.tr("Drop did not open in time. Try again, or run takumi drop in a terminal to see why.");
            page.running = false;
        }
    }
    Process {
        id: chooser
        command: ["takumi", "files", "choose", "--several", "--title", Words.tr("Offer files")]
        stdout: StdioCollector {
            onStreamFinished: store.add(text.split("\n").filter(f => f.trim() !== ""))
        }
    }
    Process {
        id: letter
        command: ["takumi", "drop", "let-in"]
        onExited: (exitCode, exitStatus) => { if (exitCode === 0) store.shut = false; else store.refused = true; }
    }
    Process {
        id: page
        stdout: SplitParser {
            onRead: line => {
                let j = null;
                try { j = JSON.parse(line); } catch (e) { return; }
                store.heard(j);
            }
        }
        stderr: SplitParser { onRead: line => { if (line.trim() !== "") store.trouble = line.trim(); } }
        onExited: store.closed = true
    }
}
