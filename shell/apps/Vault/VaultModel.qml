// What the Vault window knows, all of it from `takumi vault` (lib/vault.sh, docs/vault.md): the logins and the
// sign-in codes without their secrets, each code as it is now, and where the secrets are kept. A password is
// asked for only when you press to see it, and forgotten when you look away; a new or changed one goes to the
// command on its standard input, never in its arguments.
import QtQuick
import Quickshell
import Quickshell.Io
import "../Look"

QtObject {
    id: model

    property var logins: []          // [{ id, name, username, url, notes, code }]
    property var codes: []           // [{ id, issuer, account, period, digits }]
    property var now: ({})           // id -> { code, next, period, step }: the code and the stretch of time it is for
    property bool codesRead: false
    property bool codesFailed: false         // the codes could not be made: say so, never "…" for ever
    property string store: ""        // "keyring" or "file"
    property bool loaded: false
    property string problem: ""      // the list could not be read: nothing is shown, nothing is written
    property string notice: ""
    property bool saving: false
    property string shownId: ""      // the login whose password is on screen
    property string shown: ""
    property string made: ""         // the password just made
    property int madeBits: 0
    property bool makeAgain: false
    property int length: 20
    property bool symbols: true
    property int seconds: Math.floor(Date.now() / 1000)
    signal saved(string id)

    function left(id) { const c = now[id]; return c ? c.period - seconds % c.period : 0; }
    function code(id) {   // the code for this stretch of time; the one after it is already here when the time turns
        const c = now[id]; if (!c) return "";
        const step = Math.floor(seconds / c.period);
        return step === c.step ? c.code : step === c.step + 1 ? c.next : "";
    }
    // The codes were read and this one was not among them: its key is gone, or makes no code (commands/vault/codes).
    function codeless(id) { return codesFailed || (codesRead && !now[id]); }
    function spaced(code) { const half = Math.ceil(code.length / 2); return code ? code.slice(0, half) + " " + code.slice(half) : ""; }

    function say(text) { notice = text; quiet.restart(); }
    function refresh() { if (!listProc.running) listProc.running = true; }
    function refreshCodes() { if (!codesProc.running) codesProc.running = true; }
    function copy(id, what) { run(["takumi", "vault", "copy", id, what]); }
    function remove(id) { if (shownId === id || showProc.id === id) hide(); run(["takumi", "vault", "remove", id]); }
    function scan() { run(["takumi", "vault", "scan"]); }
    function reveal(id, command) {
        hide();
        if (showProc.running) { say(Words.tr("Wait for Vault to finish reading, then try again")); return; }
        showProc.id = id;
        showProc.command = command;
        showProc.running = true;
    }
    function show(id) { reveal(id, ["takumi", "vault", "show", id, "password"]); }
    // Ignore a late reply after a tab change, cancellation or focus loss.
    function hide() { showProc.id = ""; shownId = ""; shown = ""; }
    function make() {
        made = "";
        madeBits = 0;
        if (makeProc.running) { makeAgain = true; return; }
        makeAgain = false;
        makeProc.command = ["takumi", "vault", "generate", String(length), "--json"].concat(symbols ? [] : ["--no-symbols"]);
        makeProc.running = true;
    }
    function generated(code, text) {
        // Length and symbols may have changed several times during the read.
        if (makeAgain) { make(); return; }
        let got;
        try { got = JSON.parse(text); } catch (e) { got = null; }
        if (code !== 0 || !got || typeof got.value !== "string" || got.value.length !== length || !Number.isInteger(got.bits)) {
            say(Words.tr("That did not work"));
            return;
        }
        madeBits = got.bits;
        made = got.value;
    }
    // A sealed copy: written to Documents; its key shown like a password; one brought in, with its key if it came
    // from another computer. That key goes to the command's input and opens this one copy only: this computer's
    // own Vault key is never replaced by it (takumi vault import --key-on-stdin).
    function exportCopy() { run(["takumi", "vault", "export"], "export"); }
    function showKey() { reveal("key", ["takumi", "vault", "key", "show"]); }
    function copyKey() { if (shownId === "key" && shown) send(["takumi", "vault", "clip"], null, shown); }
    function importCopy(file, key) {
        if (key) send(["takumi", "vault", "import", "--key-on-stdin", file], null, key);
        else run(["takumi", "vault", "import", file]);
    }
    function copyMade() { if (made) send(["takumi", "vault", "clip"], null, made); }
    // login: { id, name, username, url, notes, password, seed }; password and seed are left out to keep them.
    function save(login) { send(["takumi", "vault", "save"], login); }
    function addCode(text, issuer, account) { send(["takumi", "vault", "add-code"], { text: text, issuer: issuer, account: account }); }

    function run(command, kind) {
        if (actProc.running) return;
        actProc.kind = kind || "";
        actProc.command = command;
        actProc.running = true;
    }
    function send(command, what, plain) {
        if (sendProc.running) { say(Words.tr("Wait for Vault to finish reading, then try again")); return; }
        saving = command[2] === "save" || command[2] === "add-code";
        sendProc.text = plain !== undefined ? plain : JSON.stringify(what);
        sendProc.command = command;
        sendProc.running = true;
    }
    function sent(code, out, err) {
        const writing = saving;
        saving = false;
        const result = out.trim().split("\n").pop();
        const why = err.trim().split("\n").pop();
        if (code !== 0 || (writing && !/^[0-9a-f]{8}$/.test(result))) {
            say(why || Words.tr("That did not work"));
            return;
        }
        if (writing) saved(result);
        if (why) say(why);
        else if (!writing && result) say(result);
        refresh();
    }

    // The clock the codes run by. A code is asked for again when its stretch of time ends.
    property Timer tick: Timer {
        interval: 1000; repeat: true; running: true
        onTriggered: {
            model.seconds = Math.floor(Date.now() / 1000);
            for (const id in model.now) {
                if (Math.floor(model.seconds / model.now[id].period) !== model.now[id].step) { model.refreshCodes(); break; }
            }
        }
    }
    property Timer quiet: Timer { interval: 4000; onTriggered: model.notice = "" }
    property Timer lookAway: Timer { interval: 20000; running: model.shownId !== ""; onTriggered: model.hide() }

    property Process listProc: Process {
        command: ["takumi", "vault", "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const got = JSON.parse(text);
                    model.logins = got.logins ?? [];
                    model.codes = got.codes ?? [];
                    model.store = got.store ?? "";
                    model.problem = "";
                    model.loaded = true;
                    model.refreshCodes();
                } catch (e) {}
            }
        }
        stderr: StdioCollector { onStreamFinished: { const t = text.trim(); if (t) model.problem = t.split("\n").pop(); } }
    }
    property Process codesProc: Process {
        command: ["takumi", "vault", "codes"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const at = Math.floor(Date.now() / 1000), next = {};
                    for (const c of JSON.parse(text)) next[c.id] = { code: c.code, next: c.next || "", period: c.period, step: Math.floor(at / c.period) };
                    model.now = next;
                    model.codesFailed = false;
                    model.codesRead = true;
                } catch (e) { console.warn("Vault could not read the code list"); }
            }
        }
        stderr: StdioCollector { onStreamFinished: { if (text.trim()) console.warn("Vault could not refresh codes"); } }
        onExited: code => { if (code !== 0) { model.codesFailed = true; console.warn("vault codes: status", code); } }
    }
    property Process showProc: Process {
        property string id: ""
        stdout: StdioCollector {
            onStreamFinished: { const t = text.replace(/\n$/, ""); if (t && showProc.id !== "") { model.shown = t; model.shownId = showProc.id; } }
        }
        onExited: code => { if (code !== 0 && showProc.id !== "") model.say(showProc.id === "key" ? Words.tr("The key could not be read") : Words.tr("Vault has no password for that login")); }
    }
    property Process makeProc: Process {
        stdout: StdioCollector { id: generatedOut }
        onExited: code => model.generated(code, generatedOut.text)
    }
    // Copying, removing, reading a QR code: the command's last line is what happened.
    property Process actProc: Process {
        property string kind: ""           // "export": the line is where the copy was written
        stdout: StdioCollector {
            onStreamFinished: {
                const t = text.trim().split("\n").pop();
                if (!t) return;
                if (actProc.kind === "export" && t.startsWith("/")) model.say(Words.tr("A sealed copy is at {path}", { path: t.replace(Quickshell.env("HOME") + "/", "~/") }));
                else model.say(t);
            }
        }
        stderr: StdioCollector { onStreamFinished: { const t = text.trim(); if (t) model.say(t.split("\n").pop()); } }
        onExited: model.refresh()
    }
    // Anything secret on its way out: written to the command's input, which is then closed.
    property Process sendProc: Process {
        property string text: ""
        stdinEnabled: true
        onStarted: { write(text); text = ""; stdinEnabled = false; }
        stdout: StdioCollector { id: sentOut }
        stderr: StdioCollector { id: sentErr }
        onExited: code => {
            text = "";
            stdinEnabled = true;
            model.sent(code, sentOut.text, sentErr.text);
        }
    }

    Component.onCompleted: { refresh(); make(); }
}
