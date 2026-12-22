// Approvals: when an app or a command needs your password to change the system, the Core asks for it.
// Two sources. An app asks through polkit; this session's polkit agent is the shell itself. A command run
// with `sudo -A` asks through takumi approve askpass, which hands the shell a FIFO to write the answer to.
// A third asks no password: an AI agent wants to run one of Takumi's commands that changes something (takumi
// agent ask, from takumi mcp serve); the answer is once, task, tonight or no, written the same way. The keyring asks
// through Takumi's prompter (default/keyring/prompter.py): a password with its own words (askWith), or a yes
// or no (confirm), each answered through the same FIFO. The screen-share picker (default/portal/core.py, for
// xdg-desktop-portal's ScreenCast) asks which screens or windows an app may see: share(fifo, app, types,
// multiple, dynamic), answered "monitor:<connector>" and "window:<id>" separated by spaces, or an empty line for no.
// Hands asks the same way before anything that cannot be taken back (ask.json, read by Hands/HandsState.qml): its
// question, what it is about, its own words for yes and no, and a countdown when it goes on by itself; Enter is yes,
// Esc is no, written to its answer file (kind "hands"). See docs/approvals.md and docs/hands.md.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Polkit
import "../Look"
import "../Hands"
import "../Look/Undo.js" as Undo
import "AgentAct.js" as AgentAct

QtObject {
    id: approvals
    property PolkitAgent agent: PolkitAgent { path: "/org/takumi/PolkitAgent" }
    readonly property var flow: agent.flow

    property string askFifo: ""            // a waiting takumi approve askpass
    property string askWhy: ""
    property string askWho: ""             // the AI agent that ran the sudo, when one did
    property string askWhat: ""            // what it wants to run
    property double lastAnswer: 0          // sudo asks again after a wrong password; a quick second ask means that
    property bool askFailed: false
    property string askTitle: ""           // askWith: the asker's own title, detail and what the field holds
    property string askDetail: ""
    property string askHint: ""
    property string askName: ""            // a keyring's name, put into the translated detail as {name}
    property string askWrong: ""           // the asker's own sentence for a wrong answer

    // A yes or no with no password (the keyring's "Store passwords unencrypted?"): its title, detail and the
    // word for yes; "yes" or an empty line back.
    property string confirmFifo: ""
    property string confirmTitle: ""
    property string confirmDetail: ""
    property string confirmYes: ""
    property string confirmNo: ""      // the word for no; Cancel when empty
    property string confirmGlyph: ""   // the card's mark; the lock when empty
    property string confirmPicture: "" // a picture the question is about, shown on the card (an app's sky)

    // What an app may see: its name, the kinds it asked for (1 screens, 2 windows, 3 both) and whether it may
    // have more than one.
    property string shareFifo: ""
    property string shareApp: ""
    property int shareTypes: 1
    property bool shareMultiple: false
    property string shareDynamic: ""       // niri's Dynamic Cast Target, when windows were asked: chosen as you go
    // Which app opens a file or a link (default/portal/core.py, AppChooser): the apps offered, by desktop id, the
    // last one chosen first; what is opened, a file's name or a link.
    property string chooseFifo: ""
    property string chooseWhat: ""
    property var chooseApps: []
    property string chooseLast: ""         // the one chosen last time, when it is among them

    // An agent's request (takumi agent ask): who, what for in words, the exact takumi line, and whether a grant with an end ("For this task", "Until tonight")
    // may be offered (never for a command that can lose work or money).
    property string agentFifo: ""
    property string agentWho: ""
    property string agentTitle: ""
    property string agentLine: ""
    property bool agentGrantable: false
    property var agentFrom: ({})           // whose question a FIFO's is: {fifo, session}, said just before it (takumi agent ask)
    readonly property string agentSession: agentFifo !== "" && agentFrom.fifo === agentFifo ? agentFrom.session : ""
    // Every command's summary and undo line (takumi --manifest), read once, and again when an agent asks for one
    // it does not hold: the card says the act ("Claude Code wants to turn Bluetooth off") and whether Earlier can
    // put it back (AgentAct.js).
    property var manifest: ({})
    property Process manifestReader: Process {
        running: true
        command: ["takumi", "--manifest"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const next = {};
                    for (const c of JSON.parse(this.text)) next[c.group + " " + c.name] = { summary: c.summary, title: c.title, undo: c.undo ?? "" };
                    approvals.manifest = next;
                } catch (e) {}
            }
        }
    }
    readonly property var agentEntry: { const k = AgentAct.key(agentLine, manifest); return k ? manifest[k] : null; }
    readonly property string agentAct: AgentAct.act(agentEntry, agentLine)
    // How it goes back, as Ask's cards say it: {how, stays}.
    readonly property var agentUndo: Undo.says(agentEntry ? agentEntry.undo : "", AgentAct.args(agentLine, manifest))

    // Hands' question (ask.json): its words, and the seconds before it goes on by itself (0: it waits for you).
    readonly property var handsAsk: HandsState.asking ? HandsState.ask : null
    readonly property int handsCountdown: handsAsk ? Math.max(0, Math.round(Number(handsAsk.countdown ?? 0) || 0)) : 0
    readonly property string handsYes: handsAsk && handsAsk.yes ? String(handsAsk.yes) : Words.tr("Go on")
    readonly property string handsNo: handsAsk && handsAsk.no ? String(handsAsk.no) : Words.tr("Stop")
    function handsAnswer(yes) { if (kind === "hands") HandsState.answer(yes); }

    readonly property string kind: askFifo !== "" ? "askpass" : handsAsk ? "hands" : agentFifo !== "" ? "agent" : confirmFifo !== "" ? "confirm" : shareFifo !== "" ? "share" : chooseFifo !== "" ? "choose"
        : (agent.isActive && flow ? "polkit" : "")
    readonly property bool active: kind !== ""
    readonly property bool failed: kind === "polkit" ? !!flow.failed : askFailed
    readonly property bool busy: kind === "polkit" && !flow.isResponseRequired && !flow.isCompleted
    readonly property bool echo: kind === "polkit" && !!flow.responseVisible
    readonly property string title: kind === "hands" ? String(handsAsk.question ?? "")
        : kind === "agent" ? (agentAct ? Words.tr("{agent} wants to {act}", { agent: agentWho, act: agentAct })
                                                             : Words.tr("{agent} wants to change something", { agent: agentWho }))
        : kind === "confirm" ? Words.tr(confirmTitle)
        : kind === "choose" ? (chooseWhat ? Words.tr("Open “{name}” with", { name: chooseWhat }) : Words.tr("Open with"))
        : kind === "share" ? Words.tr(shareTypes === 2 ? "{app} wants to share a window" : shareTypes === 1 ? "{app} wants to share your screen"
            : "{app} wants to share your screen or a window", { app: shareApp || Words.tr("An app") })
        : kind === "askpass" && askTitle ? Words.tr(askTitle)
        : kind === "askpass" ? (askWho ? Words.tr("{agent} asks for your password", { agent: askWho })
                                                          : askWhy ? Words.tr(askWhy) : Words.tr("Your password, to change the system"))
        : kind === "polkit" ? titleFor(flow.actionId) : ""
    // An action with no words of its own: polkit's message says what it is.
    // An agent's ask: why (when the command said) and what it wants to run, for you to weigh.
    // An agent's ask, and Hands': whether it can be put back and what would not come back (D15), else what it is for.
    readonly property string detail: kind === "hands" ? [String(handsAsk.detail ?? ""), handsAsk.undo && handsAsk.undo !== "nothing" ? Undo.sentence(String(handsAsk.undo), String(handsAsk.stays ?? ""), Words.tr) : ""].filter(s => s !== "").join(" · ")
        : kind === "agent" ? (agentUndo.how === "back" ? Words.tr("Undo from Earlier") : agentUndo.how === "nothing" ? ""
                                                        : agentUndo.how ? Undo.sentence(agentUndo.how, agentUndo.stays, Words.tr) : agentAct ? "" : agentTitle) : kind === "polkit" ? (!hitFor(flow.actionId) ? plain(flow.message) : "")
        : kind === "confirm" ? Words.tr(confirmDetail)
        : kind === "share" ? Words.tr("It sees only what you choose, until it stops sharing")
        : kind === "choose" ? (chooseApps.length ? "" : Words.tr("No app here says it opens this"))
        : kind === "askpass" && askTitle ? Words.tr(askDetail, { name: askName })
        : kind === "askpass" && askWho ? [askWhy ? Words.tr(askWhy) : "", askWhat ? Words.tr("To run {command}", { command: askWhat }) : ""].filter(s => s !== "").join(" · ")
        : ""

    // What the system is asking for, in words, by polkit action.
    readonly property var titles: [
        ["org.freedesktop.bolt.", Words.tr("Allowing a dock needs your password")],
        ["org.freedesktop.udisks2.modify-device", Words.tr("Erasing a drive needs your password")],
        ["org.freedesktop.udisks2.", Words.tr("Opening a disk needs your password")],
        ["org.freedesktop.NetworkManager.", Words.tr("Changing the network needs your password")],
        ["org.freedesktop.Flatpak.", Words.tr("Installing an app needs your password")],
        ["org.freedesktop.packagekit.", Words.tr("Installing software needs your password")],
        ["org.freedesktop.login1.", Words.tr("Shutting down needs your password")],
        ["org.freedesktop.timedate1.", Words.tr("Changing the time needs your password")],
        ["org.freedesktop.hostname1.", Words.tr("Renaming the computer needs your password")],
        ["org.freedesktop.locale1.set-keyboard", Words.tr("Changing the keyboard needs your password")],
        ["org.freedesktop.locale1.", Words.tr("Changing the language needs your password")],
        ["org.freedesktop.systemd1.", Words.tr("Changing a system service needs your password")],
        ["org.opensuse.cupspkhelper.", Words.tr("Changing a printer needs your password")],
        ["org.freedesktop.fwupd.", Words.tr("Updating firmware needs your password")],
        ["org.freedesktop.UPower.PowerProfiles.", Words.tr("Changing the power mode needs your password")],
        ["org.freedesktop.accounts.", Words.tr("Changing an account needs your password")]
    ]
    // What the field holds, in its empty state.
    readonly property string hint: kind === "askpass" && askHint ? Words.tr(askHint) : Words.tr("Your password")
    function hitFor(id) { return titles.find(t => String(id ?? "").startsWith(t[0])); }
    function titleFor(id) {
        const hit = hitFor(id);
        return hit ? hit[1] : Words.tr("Your password is needed");
    }
    // polkit's own message, made plainer; polkit says it in the person's language, so only its English is reworded.
    function plain(m) {
        return String(m ?? "").replace(/[`']/g, "").replace(/^Authentication is (needed|required) to /, "To ") // words: rewords polkit's English
            .replace(/ as the super ?user\.?$/, " with administrator rights").trim();
    }

    // once, task, tonight or no, for the agent's request, through the same writer as a password.
    function decide(how) {
        if (kind !== "agent") return;
        writer.queue = writer.queue.concat([{ text: how, fifo: agentFifo }]);
        agentFifo = ""; agentWho = ""; agentTitle = ""; agentLine = ""; agentGrantable = false;
        writer.next();
    }
    function agentAsk(fifo, who, title, line, grantable) {
        agentWho = who; agentTitle = title; agentLine = line; agentGrantable = grantable === "yes"; agentFifo = fifo;
        if (!AgentAct.key(line, manifest) && !manifestReader.running) manifestReader.running = true;
    }
    function submit(secret) {
        if (kind === "askpass") { answer(secret); return; }
        if (kind === "polkit" && flow.isResponseRequired) flow.submit(secret);
    }
    // The yes or no, through the same writer: "yes", or an empty line for no.
    function confirmed(yes) {
        if (kind !== "confirm") return;
        writer.queue = writer.queue.concat([{ text: yes ? "yes" : "", fifo: confirmFifo }]);
        confirmFifo = ""; confirmTitle = ""; confirmDetail = ""; confirmYes = ""; confirmNo = ""; confirmGlyph = ""; confirmPicture = "";
        writer.next();
    }
    // The sources chosen, as the portal reads them; an empty list for no.
    function shared(picked) {
        if (kind !== "share") return;
        writer.queue = writer.queue.concat([{ text: picked.join(" "), fifo: shareFifo }]);
        shareFifo = ""; shareApp = "";
        writer.next();
    }
    // An app asking to put a picture on the sky (default/portal/core.py, Wallpaper): the picture itself.
    function sky(fifo, picture, app) {
        confirmNo = ""; confirmGlyph = "picture"; confirmPicture = picture || "";
        confirmTitle = app ? Words.tr("{app} wants to put this picture on your sky", { app: app }) : Words.tr("An app wants to put this picture on your sky");
        confirmDetail = "Only the sky changes; the colours stay";
        confirmYes = "Put it on the sky"; confirmFifo = fifo;
    }
    // The app chosen, by its desktop id, as the portal reads it; nothing for no.
    function chosen(id) {
        if (kind !== "choose") return;
        writer.queue = writer.queue.concat([{ text: id, fifo: chooseFifo }]);
        chooseFifo = ""; chooseWhat = ""; chooseApps = []; chooseLast = "";
        writer.next();
    }
    function chooseApp(fifo, what, last, apps) {
        chooseWhat = what || ""; chooseApps = (apps || "").split(" ").filter(a => a !== "");
        chooseLast = chooseApps.includes(last) ? last : ""; chooseFifo = fifo;
    }
    function share(fifo, app, types, multiple, dynamic) {
        const t = parseInt(types) & 3;
        shareApp = app; shareTypes = t || 1; shareMultiple = multiple === "yes";
        shareDynamic = /^[0-9]+$/.test(dynamic || "") ? dynamic : ""; shareFifo = fifo;
    }
    function confirm(fifo, title, detail, yes) {
        confirmNo = ""; confirmGlyph = ""; confirmPicture = "";
        confirmTitle = title; confirmDetail = detail; confirmYes = yes; confirmFifo = fifo;
    }
    // An app asking for the camera, your location and the like (default/portal/core.py): the portal's own
    // sentence for who wants what, already in your language, and Takumi's word on where the answer goes.
    function access(fifo, glyph, title) {
        confirmNo = "Don't allow"; confirmGlyph = glyph || "shield"; confirmPicture = "";
        confirmTitle = title || Words.tr("An app wants your permission");
        confirmDetail = "Takumi remembers your answer; change it under App permissions in the Palette";
        confirmYes = "Allow"; confirmFifo = fifo;
    }
    function cancel() {
        if (kind === "hands") { handsAnswer(false); return; }
        if (kind === "agent") { decide("no"); return; }
        if (kind === "confirm") { confirmed(false); return; }
        if (kind === "share") { shared([]); return; }
        if (kind === "choose") { chosen(""); return; }
        if (kind === "askpass") { answer(""); return; }
        if (kind === "polkit") flow.cancelAuthenticationRequest();
    }
    function ask(fifo, why, who, what) {
        askFailed = Date.now() - lastAnswer < 20000;
        askTitle = ""; askDetail = ""; askHint = ""; askName = ""; askWrong = "";
        askWhy = why; askWho = who || ""; askWhat = what || ""; askFifo = fifo;
    }
    // A password asked in the asker's own words; the asker says whether the last one was wrong.
    // failed: "no", "yes" (that was not it) or the asker's own sentence for what went wrong.
    function askWith(fifo, title, detail, hint, failed, name) {
        askFailed = failed !== "no" && failed !== "";
        askWrong = failed === "yes" || failed === "no" ? "" : failed;
        askWhy = ""; askWho = ""; askWhat = ""; askName = name || "";
        askTitle = title; askDetail = detail; askHint = hint; askFifo = fifo;
    }
    readonly property string wrongWords: kind === "askpass" && askWrong ? Words.tr(askWrong) : Words.tr("That was not it. Try again")
    // takumi approve askpass ended without an answer (Ctrl-C on the sudo, the terminal closed): stop asking.
    // Only for the FIFO still being asked about; a later ask has its own.
    function gone(fifo) {
        if (fifo !== "" && fifo === agentFifo) { agentFifo = ""; agentWho = ""; agentTitle = ""; agentLine = ""; agentGrantable = false; return; }
        if (fifo !== "" && fifo === shareFifo) { shareFifo = ""; shareApp = ""; return; }
        if (fifo !== "" && fifo === chooseFifo) { chooseFifo = ""; chooseWhat = ""; chooseApps = []; chooseLast = ""; return; }
        if (fifo !== "" && fifo === confirmFifo) { confirmFifo = ""; confirmTitle = ""; confirmDetail = ""; confirmYes = ""; confirmNo = ""; confirmGlyph = ""; confirmPicture = ""; return; }
        if (fifo !== askFifo) return;
        askFifo = ""; askWhy = ""; askWho = ""; askWhat = ""; askFailed = false; askTitle = ""; askDetail = ""; askHint = ""; askName = ""; askWrong = "";
    }
    // The answer goes to the FIFO through dd's stdin, never as an argument, and only into a FIFO that is there:
    // conv=nocreat never makes a file, so an askpass that is gone cannot leave the password on disk, and a FIFO
    // nobody reads any more (askpass killed outright) holds the writer five seconds at most. An answer given
    // while the last one is still being written waits for it, so none is lost and none runs over another.
    function answer(text) {
        writer.queue = writer.queue.concat([{ text: text, fifo: askFifo }]);
        if (text !== "") lastAnswer = Date.now();
        askFifo = "";
        writer.next();
    }
    property Process writer: Process {
        property var queue: []
        property string pending: ""
        function next() {
            if (writer.running || writer.queue.length === 0) return;
            const a = writer.queue[0];
            writer.queue = writer.queue.slice(1);
            if (a.fifo === "") { writer.next(); return; }
            writer.pending = a.text;
            writer.command = ["timeout", "5", "sh", "-c", '[ -p "$1" ] && exec dd of="$1" conv=nocreat status=none', "_", a.fifo];
            writer.stdinEnabled = true;
            writer.running = true;
        }
        onStarted: { writer.write(writer.pending + "\n"); writer.pending = ""; writer.stdinEnabled = false; }
        onExited: { writer.pending = ""; Qt.callLater(writer.next); }
    }
}
