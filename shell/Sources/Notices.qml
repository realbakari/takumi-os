// The notification server: messages from apps become notices in the Core. Sources/CoreState.qml queues them,
// shows their buttons, groups several from one app, counts them while do not disturb is on and holds them while
// the focused window is full screen (urgent ones still show). Every message is also written to
// ~/.local/state/takumi/notices.jsonl, one JSON object per line, which Today, Everything today and the Palette's
// "earlier" rows read. See docs/notifications.md.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications
import "../Look"
import "../Look/Messages.js" as Messages

QtObject {
    id: notices
    required property var core          // CoreState
    property bool dnd: false
    onDndChanged: notices.core.quiet = dnd
    // Newest first, this session's: { key, app, icon, summary, body, at, n, code, did }. n is the app's message
    // while it is still open (its buttons still work), else null; code is a one-time code, kept in memory only
    // and never drawn (summary and body have it as dots); did is what was last done to it ("Replied").
    property var recent: []
    readonly property int recentCap: 50
    readonly property double started: Date.now()       // what the history file holds from before this is not in recent
    property int serial: 0

    // Redact detected one-time verification codes before persisting to notices.jsonl or keeping in Today.
    function scrubCode(text, code) {
        if (!code || !text) return text;
        return String(text).split(code).join("•".repeat(code.length));
    }

    property NotificationServer server: NotificationServer {
        bodySupported: true
        actionsSupported: true
        imageSupported: true
        keepOnReload: false
        // A message stays open after its notice leaves, so its buttons still work from Everything today
        // (Core/Messages.qml), and an app may ask for an answer typed in place (its "inline-reply" action).
        persistenceSupported: true
        inlineReplySupported: true
        onNotification: n => {
            // niri says every screenshot itself too; the Core already shows the picture (Sources/Niri.qml).
            if (n.appName === "niri" && n.summary === "Screenshot captured") return;
            n.tracked = true;
            n.closed.connect(() => notices.ended(n));
            notices.heard(n);
            if (notices.dnd) notices.core.letThrough = notices.allowed();
            notices.core.message(n);
        }
    }
    // A message, written down: in recent (this session) and in the history file (unless it is only passing).
    function heard(n) {
        const code = notices.core.codeIn(n);
        const safeSummary = notices.scrubCode(n.summary ?? "", code);
        const safeBody = notices.scrubCode(String(n.body ?? "").replace(/<[^>]*>/g, ""), code);
        const urgent = n.urgency === NotificationUrgency.Critical;
        notices.serial += 1;
        notices.recent = [{ key: "n" + notices.serial, app: n.appName, entry: String(n.desktopEntry ?? ""), icon: notices.iconName(n), summary: safeSummary, body: safeBody,
                            at: Date.now(), n: n, code: code, urgent: urgent, did: "" }]
            .concat(notices.recent.map(e => e.n === n ? Object.assign({}, e, { n: null }) : e)).slice(0, notices.recentCap);
        if (!n.transient) notices.keep({ ts: Math.floor(Date.now() / 1000), app: n.appName ?? "", icon: notices.iconName(n), summary: safeSummary,
                                         body: safeBody, urgency: urgent ? "critical" : n.urgency === NotificationUrgency.Low ? "low" : "normal" });
    }

    // notify-send -i gives its icon as a picture ("image://icon/<name>"), not as the app's icon: keep the name.
    function iconName(n) {
        const img = String(n.image ?? "");
        return String(n.appIcon || (img.startsWith("image://icon/") ? decodeURIComponent(img.slice(13)) : ""));
    }

    // A message whose notice ran out (or was counted while do not disturb was on) stays open for Everything
    // today, the newest Style.keptAlive of today's; older ones are let go, and the app hears they ran out.
    // CoreState asks here before it lets a message run out (closeMessage). One put away, answered, or that the
    // app took back is gone at once.
    property var kept: []
    Component.onCompleted: notices.core.keeper = notices
    function retain(n) {
        if (!n || n.transient || !recent.some(e => e.n === n)) return false;
        const from = Messages.dayStart(Date.now());
        const keep = [n].concat(kept.filter(x => x !== n && recent.some(e => e.n === x && e.at >= from)));
        const drop = kept.filter(x => keep.indexOf(x) < 0 || keep.indexOf(x) >= Style.keptAlive);
        kept = keep.slice(0, Style.keptAlive);
        for (const old of drop) { try { old.expire(); } catch (err) {} }
        if (watched.indexOf(n) < 0) {
            watched = watched.concat([n]);
            n.summaryChanged.connect(() => notices.rewritten(n));
            n.bodyChanged.connect(() => notices.rewritten(n));
        }
        return true;
    }
    // An app that sends a new message in place of one still open (the notification spec's replaces_id) rewrites
    // it: the server changes it where it is and says nothing new. A kept message rewritten is a new message, and
    // comes to the Core as one; one still on show already reads what it says now (CoreState.live).
    property var watched: []
    property var rewrites: []
    function rewritten(n) {
        if (rewrites.indexOf(n) < 0) rewrites = rewrites.concat([n]);
        Qt.callLater(notices.comeBack);
    }
    function comeBack() {
        const all = rewrites;
        rewrites = [];
        for (const n of all) {
            if (kept.indexOf(n) < 0) continue;
            kept = kept.filter(x => x !== n);
            heard(n);
            notices.core.place(n);
        }
    }
    // The app's message closed: its buttons are gone, what it said stays.
    function ended(n) {
        kept = kept.filter(x => x !== n);
        watched = watched.filter(x => x !== n);
        rewrites = rewrites.filter(x => x !== n);
        if (recent.some(e => e.n === n)) recent = recent.map(e => e.n === n ? Object.assign({}, e, { n: null }) : e);
    }
    function noted(entry, words) { recent = recent.map(e => e.key === entry.key ? Object.assign({}, e, { did: words }) : e); }
    // Everything today's buttons: one of the app's own, an answer typed in place, a code to copy.
    function invoke(entry, id) {
        const e = recent.find(x => x.key === entry.key), n = e ? e.n : null;
        if (!n) return false;
        const a = notices.core.listOf(n.actions).find(x => String(x.identifier) === id) ?? null;
        if (!a) return false;
        if (id !== "default") noted(e, notices.core.plain(a.text));
        a.invoke();
        return true;
    }
    function reply(entry, text) {
        const e = recent.find(x => x.key === entry.key), n = e ? e.n : null, words = String(text ?? "").trim();
        if (!n || !n.hasInlineReply || !words) return false;
        noted(e, Words.tr("Replied"));
        n.sendInlineReply(words);
        return true;
    }
    function copyCode(entry) {
        const e = recent.find(x => x.key === entry.key);
        if (!e || !e.code) return false;
        copier.running = false;
        copier.environment = { TAKUMI_COPY: e.code };
        copier.running = true;
        noted(e, Words.tr("Code copied"));
        return true;
    }
    // Through wl-copy's input, never a command line.
    property Process copier: Process { command: ["sh", "-c", "printf %s \"$TAKUMI_COPY\" | wl-copy"] }

    // Super+Alt+Page Down and Page Up (IPC: notices next | previous) go through the messages waiting behind the
    // one on show: next sends it to the back and brings the one behind it; previous brings the last one back.
    // Each keeps a moment on show, as a press on "3 more" does. A flash (Takumi's own notice) is not queued.
    function next() { notices.core.nextNotice(); }
    function previous() {
        const c = notices.core, q = c.queue;
        if (c.flash || q.length < 2) return;
        const last = q[q.length - 1];
        if (last.left < 1500) last.left = 1500;
        c.setQueue([last].concat(q.slice(0, -1)), true);
    }

    // `takumi switch dnd` keeps a flag file; read it at start and whenever it is toggled (IPC). Nothing else reads
    // it again, so a toggle that comes while the last read still runs (two presses close together) reads it once
    // more afterwards: dropped, do not disturb would stay as it was until the next toggle.
    property bool probeAgain: false
    property Process probe: Process {
        running: true
        command: ["test", "-e", Quickshell.env("HOME") + "/.local/state/takumi/dnd"]
        onExited: code => {
            notices.dnd = code === 0;
            if (notices.probeAgain) { notices.probeAgain = false; Qt.callLater(notices.refreshDnd); }
        }
    }
    // Who still gets through: "allow<tab>name" lines Focus writes into the flag (docs/focus.md), read as a message
    // comes in while it is on; a flag touched by takumi switch dnd has none.
    property FileView allowFile: FileView {
        path: Quickshell.env("HOME") + "/.local/state/takumi/dnd"
        blockAllReads: true
        printErrors: false
    }
    function allowed() {
        allowFile.reload();
        return String(allowFile.text() ?? "").split("\n").filter(l => l.startsWith("allow\t")).map(l => l.slice(6).trim()).filter(w => w !== "");
    }
    function refreshDnd() { if (probe.running) probeAgain = true; else probe.running = true; }

    // One line per message, appended; the file is trimmed to its last 200 lines once it passes 400.
    readonly property string historyPath: Quickshell.env("HOME") + "/.local/state/takumi/notices.jsonl"
    property var pending: []
    function keep(entry) { pending = pending.concat([JSON.stringify(entry)]); if (!writer.running) flush(); }
    function flush() {
        if (!pending.length) return;
        const lines = pending.join("\n"); pending = [];
        writer.command = ["sh", "-c", 'f=$1; mkdir -p "${f%/*}"; printf "%s\\n" "$2" >> "$f"; [ "$(wc -l < "$f")" -gt 400 ] && { tail -n 200 "$f" > "$f.new" && mv "$f.new" "$f"; } || true', "_", historyPath, lines];
        writer.running = true;
    }
    property Process writer: Process { onExited: notices.flush() }

    // What apps said today, newest first, for Today and Everything today: this session's messages, and from the file
    // what came before it, so a desktop that started again at noon still has the morning. recall reads the file again;
    // whoever shows the list asks as it opens.
    property var lines: []
    property FileView history: FileView {
        path: notices.historyPath
        printErrors: false
        onLoaded: {
            const out = [];
            for (const l of text().split("\n")) { if (!l) continue; try { out.push(JSON.parse(l)); } catch (e) {} }
            notices.lines = out;
        }
    }
    function recall() { history.reload(); }
    function today(nowMs) { return Messages.today(recent, lines, started, nowMs, recentCap); }
}
