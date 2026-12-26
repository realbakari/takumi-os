// The Core's shared state: which screen it is open on, which open shape it takes (the Palette, Quick
// settings or Today), and the notices it shows. One instance in shell.qml; every screen's Core binds to it.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications
import "../Look"
import "../Look/Apart.js" as Apart
import "../Look/Messages.js" as Messages

QtObject {
    id: state
    required property var niri
    property string openOn: ""             // output name, or "" when closed
    property string query: ""              // what the field starts with when it opens (a topic: "wifi", "power")
    property string view: ""               // "" Palette, "quick", "today", "keys", "sound", "display", "network", "cockpit"

    property Readings readings: Readings {}               // what you keep in the Core at rest
    property Carried carried: Carried { core: state }   // files dropped on the Core at rest, to drop somewhere else

    property string workAsks: ""           // the screen where your work shows an agent's question beside its windows (Core/Work.qml)

    function target() { return niri.focusedOutput || (Quickshell.screens.length ? Quickshell.screens[0].name : ""); }
    function toggle() { if (openOn) openOn = ""; else { view = ""; openOn = target(); } }
    signal returnToSearch()
    function show() {
        if (openOn === target() && view === "") returnToSearch();
        view = ""; openOn = target();
    }
    function close() { openOn = ""; }
    function search(text) { query = text || ""; view = ""; openOn = target(); }
    // A panel starts a conversation in the Core (a command that asks, such as "Keep this?" after a screen
    // changes): the Palette on the screen in use takes the row and runs it (Open.qml).
    property var converseRow: null
    function converse(row) { converseRow = row; query = ""; view = ""; openOn = target(); }
    // Something you said to Takumi (Sources/Companion.qml): the Palette on the screen in use runs it as a
    // conversation without opening (Open.qml); a question it asks opens the Core, as any conversation's does.
    property var companion: null
    property var askRow: null
    function ask(row) { askRow = row; }
    // Quick settings, Today, Keys, Sound, Display, Network, and Ask and agents (cockpit): pressing the same door closes the Core.
    function open_(shape) { if (openOn && view === shape) { openOn = ""; return; } view = shape; openOn = target(); }
    function quick() { open_("quick"); }
    function today() { open_("today"); }
    function keys() { open_("keys"); }
    function sound() { open_("sound"); }
    function display() { open_("display"); }
    function network() { open_("network"); }
    function cockpit() { open_("cockpit"); }
    // Everything today (Core/Messages.qml), reached from Today; replyTo is a message to answer there at once.
    property var replyTo: null
    function messages() { open_("messages"); }

    // Notices (docs/notifications.md). Two kinds share the capsule. Takumi's own is a flash (volume, a theme,
    // a command that ran, a screenshot): the newest replaces the last and it leaves after a moment. Messages
    // from apps (Sources/Notices.qml hands them over) wait in a queue, newest first. One shows at a time with
    // "3 more" for the rest; several from one app are one entry with their number on its icon; each shows for
    // five seconds, eight when it has buttons, and an urgent one stays until it is put away. A flash shows over
    // the queue, which comes back after it. Nothing counts down while the Core is open or the pointer rests on
    // the notice. While do not disturb is on (quiet), messages are only counted, urgent ones aside, and turning
    // it off says how many came in. While the focused window is full screen (a video, a game, a presentation),
    // messages wait instead (held) and come in when it leaves full screen; urgent ones still show, and Takumi's
    // own flashes are never held. The same while you share your screen (a call, a stream, remote help: niri
    // says so, Niri.qml), so an app's message never shows to the people watching (docs/sharing.md). Do not
    // disturb itself is left as it is.
    property var flash: null               // { icon, title, detail, value, image, thumb, open, file (dragged out by its picture), code, actions: [{ id, text, run }], act }
    property var queue: []                 // [{ key, image, urgent, left, items: [{ n, summary, body, code, actions: [{ id, text }], at }] }]
    property bool quiet: false             // do not disturb (Notices.qml keeps it)
    property int noticesHeld: 0            // messages that came in while it was quiet
    property var letThrough: []            // names that still get through do not disturb: a Focus kind's people and apps (Notices.qml)
    property var heldFrom: []              // the apps they came from, newest first
    property var waiting: []               // messages that came in over a full-screen window, oldest first
    property bool noticeHovered: false     // the pointer rests on the notice
    // A one-time code outlives its message (docs/notifications.md): its notice shows as any other, then the code
    // alone waits in the Core at rest until Style.codeStay after it came, out of the way of the strip.
    property var keptCode: null            // { code, app, at }: the newest only
    property string codeAsked: ""          // the code on its way to the clipboard
    property string codeCopied: ""         // the code just copied: it says so where it was pressed
    property int noticeSerial: 0           // counts each different notice that shows: a screen reader speaks it
    property double ticked: 0

    // The focused window fills its screen edge to edge: full screen. niri reports the window's tile size; a
    // maximized column keeps the gaps and the Core's band, so only full screen matches the screen's own size.
    readonly property bool fullScreen: fullScreenWindow() !== null
    readonly property bool sharing: niri ? niri.sharing === true : false
    readonly property bool holding: fullScreen || sharing
    onHoldingChanged: if (!holding) releaseWaiting()
    // The people watching must not read a code that was already on show.
    onSharingChanged: if (sharing && head && !head.urgent && head.items.some(i => i.code)) runOut([head])
    readonly property var head: queue.length ? queue[0] : null
    readonly property var headItem: head ? head.items[0] : null
    readonly property bool noticeActive: flash !== null || head !== null
    readonly property string noticeIcon: flash ? flash.icon : "bell"
    readonly property string noticeTitle: flash ? flash.title : headItem ? (live(headItem, "summary") || head.key) : ""
    readonly property string noticeDetail: flash ? flash.detail : headItem ? firstLine(live(headItem, "body")) : ""
    readonly property int noticeValue: flash ? flash.value : -1                    // 0..100 draws a meter; -1 draws none
    readonly property string noticeImage: flash ? flash.image : head ? head.image : ""   // an app's icon, or a picture
    readonly property bool noticeThumb: flash ? flash.thumb : false                // noticeImage is a screenshot, not an icon
    readonly property string noticeOpen: flash ? flash.open : ""                   // a file or link a press opens
    readonly property string noticeFile: flash ? flash.file : ""                   // the file its picture stands for
    readonly property string noticeCode: flash ? flash.code : headItem ? headItem.code : ""   // a one-time code to copy
    readonly property double noticeCodeAt: !flash && headItem && headItem.code ? headItem.at : 0   // when it came
    readonly property var noticeSource: flash ? null : headItem ? headItem.n : null           // the app's notification
    readonly property var noticeActions: (flash ? flash.actions : headItem ? headItem.actions : []).filter(a => a.id !== "default" && a.text !== "").slice(0, flash ? 4 : 3)
    readonly property int noticeGroup: !flash && head ? head.items.length : 1      // messages in the entry on show
    readonly property int noticeTimes: !flash && headItem ? (headItem.times || 1) : 1   // the same message, said this many times
    readonly property int noticeMore: !flash && head ? queue.length - 1 : 0        // other entries waiting behind it

    // Takumi's own notices: the calls every command, key and surface already makes.
    function notice(icon, title, detail, value) { showFlash({ icon: icon, title: title, detail: detail, value: value }, Style.holdFor((title || "") + " " + (detail || ""))); }
    // Something worth reading (what happened to an update) stays longer.
    function announce(icon, title, detail, seconds) { showFlash({ icon: icon, title: title, detail: detail, keep: true }, Math.max(2, seconds) * 1000); }
    // A notice that offers to open what it is about: a recording, a link read from a code.
    function offer(icon, title, detail, open, seconds) { showFlash({ icon: icon, title: title, detail: detail, open: open, keep: true }, Math.max(2, seconds) * 1000); }
    // niri saved a screenshot: show it, a press away from opening. Buttons for it go in actions as
    // { id, text, run }: pressing one runs its command.
    function shot(path) {
        if (!path) { showFlash({ icon: "shot", title: Words.tr("Screenshot copied"), detail: Words.tr("Paste it anywhere") }, 3000); return; }
        showFlash({ icon: "shot", title: Words.tr("Screenshot copied"), detail: Words.tr("Saved in Pictures · drag it anywhere"), open: path, file: path, thumb: true,
                    image: "file://" + path.split("/").map(encodeURIComponent).join("/"),
                    actions: [{ id: "markup", text: Words.tr("Mark up"), run: ["takumi", "screen", "markup", path] },
                              { id: "words", text: Words.tr("Copy the words"), run: ["takumi", "studio", "text", path] },
                              { id: "ask", text: Words.tr("Ask"), run: ["takumi", "ask", "open", "--about", path] },
                              { id: "carry", text: Words.tr("Carry"), run: ["takumi", "files", "carry", path] }] }, 8000);
    }
    // While the Core is open no notice shows: one worth reading (keep: announce, offer) waits for it to close, and a
    // passing one, the volume's, neither waits nor takes its place.
    function showFlash(f, ms) {
        if (openOn && flash && flash.keep && !f.keep) return;
        const icon = f.icon || "cmd", title = f.title || "", detail = f.detail || "";
        const same = flash !== null && flash.icon === icon && flash.title === title && flash.detail === detail;
        flash = { icon: icon, title: title, detail: detail, value: f.value ?? -1, image: f.image || "", thumb: !!f.thumb,
                  open: f.open || "", file: f.file || "", code: f.code || "", actions: f.actions || [], act: f.act || null, keep: !!f.keep };
        if (!same) noticeSerial += 1;
        flashTimer.interval = ms;
        if (noticeHovered || (openOn && flash.keep)) flashTimer.stop(); else flashTimer.restart();
    }
    onOpenOnChanged: if (flash && flash.keep) { if (openOn) flashTimer.stop(); else if (!noticeHovered) flashTimer.restart(); }
    function endFlash() { flashTimer.stop(); flash = null; if (!queue.length) noticeHovered = false; }

    // A message from an app (Notices.qml): queued, or only counted while it is quiet. One never shown is still
    // in Today and in the Palette's earlier rows.
    function message(n) {
        if (!n) return;
        n.closed.connect(() => state.forget(n));
        place(n);
    }
    function place(n) {
        const urgent = n.urgency === NotificationUrgency.Critical;
        const app = appOf(n);
        if (quiet && !urgent && !letsThrough(n)) {
            if (!n.transient) { noticesHeld += 1; heldFrom = [app].concat(heldFrom.filter(a => a !== app)).slice(0, 6); }
            closeMessage(n, "expire");
            return;
        }
        // Over a full-screen window, or while you share the screen, it waits; a passing one (now playing) is not
        // worth keeping. A long film's worth of messages keeps its newest fifty.
        if (holding && !urgent) {
            if (n.transient) { closeMessage(n, "expire"); return; }
            const keep = waiting.concat([n]);
            waiting = keep.slice(-50);
            for (const old of keep.slice(0, -50)) closeMessage(old, "expire");
            return;
        }
        let actions = listOf(n.actions).map(a => ({ id: String(a.identifier ?? ""), text: plain(a.text) }));
        // An app that takes an answer typed in place gets Reply, which opens Everything today on it.
        if (n.hasInlineReply === true) actions = [{ id: "inline-reply", text: Words.tr("Reply") }].concat(actions.filter(a => a.id !== "inline-reply"));
        const item = { n: n, summary: String(n.summary ?? ""), body: String(n.body ?? ""), code: codeIn(n), actions: actions, at: Date.now() };
        const left = urgent ? Infinity : item.code || actions.some(a => a.id !== "default" && a.text !== "") ? 8000 : 5000;
        if (item.code) dropCode();   // the newest code is the one being waited for
        const old = queue.find(e => e.key === app) ?? null;
        // The same words again from the same app within ten minutes: one card that counts, not another card.
        // The one said before is put away; the new one keeps the buttons (Look/Messages.js same).
        const prev = old ? old.items[0] : null;
        const twin = prev && Messages.same({ app: app, summary: prev.summary, body: prev.body, at: prev.since || prev.at },
                                           { app: app, summary: item.summary, body: item.body, at: item.at }, Messages.twinWindow);
        if (twin) { item.times = (prev.times || 1) + 1; item.since = prev.since || prev.at; closeMessage(prev.n, "expire"); }
        const rest = old ? (twin ? old.items.slice(1) : old.items) : [];
        const entry = old ? { key: app, image: iconOf(n) || old.image, urgent: old.urgent || urgent, left: Math.max(old.left, left), items: [item].concat(rest).slice(0, 20) }
                          : { key: app, image: iconOf(n), urgent: urgent, left: left, items: [item] };
        let next = [entry].concat(queue.filter(e => e !== old));
        // A dozen apps at once: the oldest ordinary ones make room.
        const spill = next.filter((e, k) => k >= 12 && !e.urgent);
        if (spill.length) next = next.filter(e => spill.indexOf(e) < 0);
        setQueue(next, false);
        noticeSerial += 1;
        for (const e of spill) for (const i of e.items) closeMessage(i.n, "expire");
    }
    // The window left full screen, or the share stopped: what waited comes in, oldest first, so the newest is
    // on show.
    function releaseWaiting() {
        const all = waiting;
        waiting = [];
        for (const n of all) place(n);
    }
    // The focused window when it is full screen on its screen, else null. A niri that says so itself is believed.
    function fullScreenWindow() {
        const w = niri && niri.focusedWindow ? niri.focusedWindow() : null;
        if (!w) return null;
        if (w.is_fullscreen === true) return w;
        if (w.is_floating) return null;
        const ws = listOf(niri.workspaces).find(x => x.id === w.workspace_id);
        const screen = ws ? listOf(Quickshell.screens).find(x => x.name === ws.output) : null;
        const size = w.layout?.tile_size;
        return screen && size && size[0] >= screen.width - 1 && size[1] >= screen.height - 1 ? w : null;
    }
    // The app took its message back, or it was answered or put away: it leaves the queue, or stops waiting.
    function forget(n) {
        if (waiting.indexOf(n) >= 0) waiting = waiting.filter(x => x !== n);
        let changed = false;
        const next = [];
        for (const e of queue) {
            const items = e.items.filter(i => i.n !== n);
            if (items.length !== e.items.length) changed = true;
            if (items.length) next.push(items.length === e.items.length ? e : Object.assign({}, e, { items: items }));
        }
        if (changed) setQueue(next, true);
    }
    function setQueue(next, speak) {
        const before = queue.length ? queue[0] : null;
        queue = next;
        if (speak && next.length && next[0] !== before) noticeSerial += 1;
        if (!flash && !next.length) noticeHovered = false;
    }
    // Takes an entry off the queue and closes what it holds, all but the one whose action is running (the app
    // closes that one itself).
    function drop(e, keep) {
        setQueue(queue.filter(x => x !== e), true);
        for (const i of e.items) if (i.n !== keep) closeMessage(i.n, "dismiss");
    }
    // A message that runs out stays open while Notices.qml keeps it for Everything today (keeper.retain).
    property var keeper: null
    function closeMessage(n, how) {
        if (how === "expire" && keeper && keeper.retain(n)) return;
        try { if (how === "expire") n.expire(); else n.dismiss(); } catch (err) {}
    }
    function action(item, id) {
        try { return listOf(item.n.actions).find(x => x.identifier === id) ?? null; } catch (err) { return null; }
    }
    // Five seconds each, counted only while the message is on show.
    function tick() {
        const now = Date.now(), spent = now - ticked;
        ticked = now;
        const h = queue.length ? queue[0] : null;
        if (!h) return;
        h.left -= spent;
        // An entry that waited a minute behind others is old news and goes, unless it is urgent.
        const done = queue.filter((e, k) => !e.urgent && (k === 0 ? e.left <= 0 : now - e.items[0].at > 60000));
        if (done.length) runOut(done);
    }
    // Entries whose time is up leave the queue. The code in the one that was on show stays a while longer.
    function runOut(done) {
        const h = queue.length ? queue[0] : null, coded = done.indexOf(h) >= 0 ? h.items.find(i => i.code) : null;
        setQueue(queue.filter(e => done.indexOf(e) < 0), true);
        for (const e of done) for (const i of e.items) closeMessage(i.n, "expire");
        if (coded) keepCode(coded.code, h.key, coded.at);
    }
    function keepCode(code, app, at) {
        const left = at + Style.codeStay - Date.now();
        if (left <= 0) return;
        keptCode = { code: code, app: app, at: at };
        codeTimer.interval = left;
        codeTimer.restart();
    }
    function dropCode() { codeTimer.stop(); keptCode = null; }

    // A press on the notice: a flash opens what it is about; a message runs its app's default action (the app
    // comes forward) or, with none, the app's own window comes forward when it has one (Look/Messages.js
    // senderWindow); either way the notice is put away.
    function activateNotice() {
        if (flash) {
            const f = flash;
            endFlash();
            if (f.act) f.act();
            // "window:<id>": the notice is about a window: bring it forward.
            else if (/^window:[0-9]+$/.test(f.open)) Quickshell.execDetached(["niri", "msg", "action", "focus-window", "--id", f.open.slice(7)]);
            // "agent:<process>:<window>": an agent waits for you or finished: its own tab, then its window.
            else if (/^agent:[0-9]+:[0-9]+$/.test(f.open)) Quickshell.execDetached(["takumi", "agent", "show"].concat(f.open.split(":").slice(1)));
            // "ask:": an answer: the whole conversation, in Ask, which opens on the newest.
            else if (f.open === "ask:") Quickshell.execDetached(["takumi", "ask", "open"]);
            // "health:<area>": the notice is about this computer (the disk running low): Computer Health at that area.
            else if (/^health:[a-z]+$/.test(f.open)) Quickshell.execDetached(["takumi", "health", "open", f.open.slice(7)]);
            else if (f.open) Quickshell.execDetached(Apart.argv(["gio", "open", f.open]));
            return;
        }
        const e = head;
        if (!e) return;
        const a = action(e.items[0], "default");
        drop(e, a ? e.items[0].n : null);
        if (a) { a.invoke(); return; }
        const src = e.items[0].n;
        const w = Messages.senderWindow(niri ? niri.windows : [], src ? src.appName : e.key, src ? src.desktopEntry : "");
        if (w) niri.focusWindow(w.id);
    }
    // The key for the notice on show (Super+Shift+Space): copy its code when it has one, else what a press does.
    function actNotice() {
        if (flash) { if (flash.code) copyCode(); else activateNotice(); return; }
        if (!head) { if (keptCode) copyCode(); return; }
        if (head.items[0].code) copyCode(); else activateNotice();
    }
    // One of the notice's buttons: the app's own action, or a flash's command.
    function invokeNoticeAction(id) {
        if (flash) {
            const fa = flash.actions.find(x => x.id === id) ?? null;
            endFlash();
            if (fa && fa.run) Quickshell.execDetached(Apart.argv(fa.run));
            return;
        }
        const e = head;
        if (!e) return;
        if (id === "inline-reply") { replyTo = e.items[0].n; open_("messages"); return; }
        const a = action(e.items[0], id);
        drop(e, a ? e.items[0].n : null);
        if (a) a.invoke();
    }
    // "3 more": the next one comes forward and this one waits at the back.
    function nextNotice() {
        if (flash || queue.length < 2) return;
        const h = queue[0];
        if (h.left < 1500) h.left = 1500;
        setQueue(queue.slice(1).concat([h]), true);
    }
    // The right button puts the notice on show away.
    function dismissNotice() { if (flash) endFlash(); else if (head) drop(head, null); }
    // The key that puts every notice away (Super+Escape), the ones do not disturb is counting included.
    function clearNotices() {
        // While the talk key is down, Esc arrives through the desktop's
        // Mod+Escape binding, before the listener can handle a key event.
        if (companion?.byKey && (companion.hearing || companion.mode === "writing")) {
            companion.cancel();
            return;
        }
        const all = queue, held = waiting;
        endFlash();
        dropCode();
        setQueue([], false);
        waiting = [];
        noticesHeld = 0;
        heldFrom = [];
        for (const e of all) for (const i of e.items) closeMessage(i.n, "dismiss");
        for (const n of held) closeMessage(n, "dismiss");
    }
    // The pointer resting on a notice keeps it; leaving lets it go a moment later.
    function holdNotice(on) {
        if (!noticeActive) { noticeHovered = false; return; }
        noticeHovered = on;
        if (flash) { if (on) flashTimer.stop(); else { flashTimer.interval = 1500; flashTimer.restart(); } }
        else if (!on && head && head.left < 1500) head.left = 1500;
    }
    // "Your code is 482913": the one on show, or the one kept at rest, copied through wl-copy's input, never on a
    // command line. It says Copied where it was pressed, once it is, and then it is done with.
    function copyCode() {
        const code = noticeCode || (keptCode ? keptCode.code : "");
        if (!code || codeAsked || codeCopied) return;
        codeAsked = code;
        copier.environment = { TAKUMI_COPY: code };
        copier.running = true;
    }
    function copyEnded(ok) {
        const code = codeAsked;
        codeAsked = "";
        if (!code) return;
        if (ok) { codeCopied = code; copiedTimer.restart(); return; }
        const title = Words.tr("The code could not be copied");
        showFlash({ icon: "warn", title: title }, Style.holdFor(title));
    }
    function codeDone() {
        const code = codeCopied;
        codeCopied = "";
        if (!code) return;
        if (flash && flash.code === code) endFlash();
        const e = queue.find(x => x.items[0].code === code);
        if (e) drop(e, null);
        if (keptCode && keptCode.code === code) dropCode();
    }
    // Do not disturb went off: one notice says how many came in, and a press lists them.
    onQuietChanged: {
        if (quiet || noticesHeld === 0) return;
        const count = noticesHeld, from = heldFrom;
        noticesHeld = 0;
        heldFrom = [];
        showFlash({ icon: "bell", title: Words.n(count, "A message came in", "{n} messages came in"),
                    detail: Words.tr("From {apps} · press to see them", { apps: inWords(from.map(a => Faces.sender(a))) }), act: () => state.search("earlier") }, 6000);
    }

    function listOf(l) { const out = []; if (l) for (let k = 0; k < l.length; k++) out.push(l[k]); return out; }
    function appOf(n) { return String(n.appName || n.desktopEntry || Words.tr("An app")); }
    // A message from an app named in letThrough, or whose title names someone there as a whole word ("Mum" in
    // "Mum: are you free?", not in "Mumbai"), comes through do not disturb (docs/focus.md).
    function letsThrough(n) {
        const app = appOf(n).toLowerCase(), title = plain(n.summary).toLowerCase();
        return letThrough.some(w => {
            const k = String(w).trim().toLowerCase();
            if (k === "") return false;
            if (app === k) return true;
            const esc = k.replace(/[.*+?^${}()|[\]\\]/g, "\\$&");
            return new RegExp("(^|[^a-z0-9\\u00c0-\\uffff])" + esc + "($|[^a-z0-9\\u00c0-\\uffff])").test(title);
        });
    }
    function iconName(value) {
        const text = String(value ?? "");
        if (!text.startsWith("image://icon/")) return text;
        try { return decodeURIComponent(text.slice(13)); } catch (e) { return ""; }
    }
    // History keeps a name that can follow the theme, never a live image handle.
    function iconOf(n, keepName) {
        const app = iconName(n.appIcon), drawn = Faces.find(app);
        if (drawn) return keepName ? app : drawn;
        const entry = n.desktopEntry ? DesktopEntries.byId(n.desktopEntry) : null;
        if (entry) {
            const icon = Faces.iconOf(entry.id, entry);
            if (icon) return keepName ? (entry.icon || entry.id) : icon;
        }
        const img = String(n.image ?? "");
        if (img.startsWith("image://icon/")) {
            const name = iconName(img), picture = Faces.find(name);
            if (picture) return keepName ? name : picture;
        } else if (img && !keepName) return img;
        // Only an unambiguous display name can fill in a missing desktop ID.
        // This match is for artwork alone. It never decides where a click goes.
        const sender = String(n.appName ?? "").trim().toLowerCase();
        if (!sender || n.desktopEntry) return "";
        let match = null;
        for (const e of DesktopEntries.applications.values) {
            if (String(e.name ?? "").trim().toLowerCase() !== sender) continue;
            if (match) return "";
            match = e;
        }
        if (!match) return "";
        return keepName ? (match.icon || match.id) : Faces.iconOf(match.id, match);
    }
    // What a message says now: an app may rewrite a message it already sent (a download's progress).
    function live(item, field) {
        let v;
        try { v = item.n ? item.n[field] : undefined; } catch (err) { v = undefined; }
        return String(v ?? item[field] ?? "");
    }
    function plain(text) {
        return String(text ?? "").replace(/<br\s*\/?>/gi, "\n").replace(/<[^>]*>/g, "").replace(/&lt;/g, "<").replace(/&gt;/g, ">")
            .replace(/&quot;/g, "\"").replace(/&#39;|&apos;/g, "'").replace(/&amp;/g, "&");
    }
    function firstLine(text) { return plain(text).split("\n").map(s => s.trim()).find(s => s !== "") ?? ""; }
    // A 4 to 8 digit code beside words that say it is one, in the languages Takumi speaks. A year is no code
    // ("Your login from 2026"), unless it stands right after the word ("PIN 2026", "code: 1984").
    function codeIn(n) {
        const text = plain(String(n.summary ?? "") + " " + String(n.body ?? ""));
        if (!/code|verif|passcode|one-time|\botp\b|\bpin\b|login|log.?in|sign.?in|código|codigo|clave|bestätig|anmeld|vérif|認証|確認|コード|验证|驗證|校验|msimbo|nambari ya/i.test(text)) return "";
        for (const m of text.matchAll(/(?<!\d)\d{4,8}(?!\d)/g))
            if (!/^(19|20)\d\d$/.test(m[0]) || /(code|código|codigo|pin|otp|コード|码|碼|msimbo)( is| est| ist| es| é| ni)?[\s:：]*$/i.test(text.slice(0, m.index))) return m[0];
        return "";
    }
    function inWords(names) {
        if (!names.length) return Words.tr("your apps");
        if (names.length === 1) return names[0];
        return Words.tr("{list} and {last}", { list: names.slice(0, -1).join(", "), last: names[names.length - 1] });
    }

    property Timer flashTimer: Timer { interval: Style.noticeHold; onTriggered: state.endFlash() }
    property Timer ticker: Timer {
        interval: 250
        repeat: true
        running: state.queue.length > 0 && state.flash === null && state.openOn === "" && !state.noticeHovered && !state.holding
        onRunningChanged: state.ticked = Date.now()
        onTriggered: state.tick()
    }
    property Timer codeTimer: Timer { onTriggered: state.dropCode() }
    property Timer copiedTimer: Timer { interval: Style.codeCopied; onTriggered: state.codeDone() }
    // wl-copy goes on serving the clipboard after it returns, so it must not hold this pipe; five seconds without
    // an answer is a failure, not a wait.
    property Process copier: Process {
        command: ["sh", "-c", "printf %s \"$TAKUMI_COPY\" | timeout 5 wl-copy >/dev/null 2>&1"]
        onExited: code => state.copyEnded(code === 0)
    }
}
