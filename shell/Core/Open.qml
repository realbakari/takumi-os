// The open Core: the Palette. Results stack away from the field, best match nearest it: upward from the field at
// the bottom of the Core, downward from it when the Core rests at the top (fromTop), so the field is always the
// part nearest the capsule. It is only as tall as what it holds. Keyboard: Up/Down (away from or towards the
// field), Enter, Alt+1..9, Esc clears then closes.
// Two moments borrow it. A conversation: a row marked converse runs its command here, the Core draws
// what the command says (lib/core.sh: ask, secret, confirm, note, wrong, done, card, progress) and types the answers
// back on its stdin, so a password or a yes never reaches the providers or a command line. A card
// (sharing a network) takes the rows' place. Apps can be browsed too: the empty Palette has a row of the
// apps you open most (Down from the nearest row reaches it), and "apps" shows every app as a grid (AppGrid).
// A row with a `search` (Settings and its topics) types those words into the field instead of running.
// See docs/shell.md and docs/palette.md.
import QtQuick
import Quickshell
import Quickshell.Io
import "../Look"
import "../Look/Apart.js" as Apart
import "../Look/Rank.js" as Rank
import "../Parts"

Item {
    id: pane
    required property var niri
    required property var core
    required property string output
    property bool active: false
    property int most: Style.coreOpenMax   // the room it has on this screen (Core.qml)
    // The Core rests at the top (takumi switch capsule): the field leads at the top and everything follows below it.
    readonly property bool fromTop: Style.coreTop
    // The capsule at the top: the field, the plan, the app row and a card move to the top edge, each under the one
    // before. Done with AnchorChanges: an anchor bound to `undefined` by a condition is not let go when the
    // condition changes after the shell starts (where the capsule rests is read a moment later), and an item
    // anchored at both ends ends up with a height below zero.
    states: State {
        when: pane.fromTop
        AnchorChanges { target: fieldBox; anchors.bottom: undefined; anchors.top: pane.top }
        AnchorChanges { target: planRow; anchors.bottom: undefined; anchors.top: fieldBox.bottom }
        AnchorChanges { target: strip; anchors.bottom: undefined; anchors.top: planRow.bottom }
        AnchorChanges { target: cardView; anchors.bottom: undefined; anchors.top: fieldBox.bottom }
    }

    // The conversation: { row, step: null | { kind: "ask" | "secret" | "confirm", prompt, deadline }, note,
    // tone, done, lastLine, ended, progress, finished }. While step is set the command waits for an answer; a
    // deadline (ms since the epoch) is when a timed confirm stops taking one. progress ({ n, of, words, misses })
    // is drawn as a fingertip's ridges (Fingerprint.qml); a conversation that ends well after one stays open,
    // finished, with its last words and a verb to try what it made.
    property var talk: null
    property var queued: null              // a row chosen while the last command is still ending
    readonly property bool working: !!talk && !talk.step && !talk.ended && !talk.finished
    // Intent at work: the Core's edge shimmers (Core.qml).
    readonly property bool thinking: working && talk.row.kind === "Intent"
    // Something you said to Takumi (Sources/Companion.qml): it runs here, on the screen in use, without opening
    // the Palette; its steps go to the companion, and its last words come back to it to say.
    readonly property var companion: core.companion ?? null
    Connections {
        target: pane.core
        function onAskRowChanged() {
            const r = pane.core.askRow;
            if (!r || pane.output !== pane.core.target()) return;
            pane.core.askRow = null;
            pane.beginTalk(r);
        }
    }
    property bool reveal: false            // show the secret as it is typed
    // A card in place of the rows: { kicker, title, detail, secretLabel, secret, qr }.
    property var card: null
    property bool cardReveal: false
    // The row you moved to keeps its place when the same query's rows update (a fresh Wi-Fi scan).
    property string pinnedId: ""
    // Every app, for the row on the empty Palette and the grid "apps" shows: the App provider's own rows
    // (commands/palette/index apps), read when the shell starts and rechecked when the Palette stays open, so a new
    // app can join the grid without blocking the first frame.
    property var apps: []
    property bool appsRead: false   // the list has been read once: until then the grid says it is looking, not "0"
    function showApps(rows) {
        appsRead = true;
        // Keep the last good list and its selection through a failed read.
        if (!rows.length) return;
        const selected = browsing ? apps[browse.currentIndex]?.id : undefined;
        apps = rows.map(r => Object.assign({}, r, {icon: r.appIcon}))
                   .sort((a, b) => String(a.title).localeCompare(String(b.title)));
        if (selected !== undefined)
            browse.currentIndex = Math.max(0, apps.findIndex(app => app.id === selected));
    }
    // The everyday apps lead until your own use says otherwise.
    readonly property var everyday: ["firefox", "takumi-files", "takumi-terminal", "org.gnome.TextEditor", "libreoffice-writer", "io.github.celluloid_player.Celluloid"]
    readonly property var stripApps: {
        const h = providers.history, pick = id => { const i = everyday.indexOf(String(id).replace(/^app:/, "")); return i < 0 ? 99 : i; };
        const most = apps.slice().sort((a, b) => ((h[b.id] ?? 0) - (h[a.id] ?? 0)) || (pick(a.id) - pick(b.id)));
        return most.slice(0, Style.appColumns - 2).concat([{ id: "apps:settings", title: Words.tr("Settings"), glyph: "toggle" }, { id: "apps:all", title: Words.tr("All apps"), glyph: "apps" }]);
    }
    readonly property string trimmedQuery: field.text.trim().toLowerCase()
    property string themeModeFilter: "all" // "all", "dark", "light"
    // Parse the destination once. If the filter and the destination observe
    // different keystrokes, ":" briefly filters 80 themes to five, tears
    // down the gallery, then recreates all its thumbnails on the way out.
    function gridFor(q) {
        if (["apps", "all apps", "applications", "my apps"].includes(q)) return { page: "apps" };
        if ([":", "emoji", "emojis", "symbols"].includes(q)) return { page: "emoji" };
        if (q.startsWith(":") || q.startsWith("emoji ")) return { page: "emoji", emoji: q };
        const m = q.match(/^(?:(dark|light) (?:themes?|mode|appearance)|(?:themes?|look|appearance) (dark|light))$/);
        if (m) return { page: "themes", mode: m[1] || m[2] };
        if (["theme", "themes", "look", "appearance", "wallpaper", "wallpapers", "desktop picture", "desktop background"].includes(q))
            return { page: "themes" };
        if (/^(?:themes?|look) /.test(q) && !/^themes?\s+(from|pick|browsers?|prompt|check|list)\b/.test(q))
            return { page: "themes", filter: q.replace(/^(?:themes?|look)\s+/, "") };
        return {};
    }
    readonly property var gridQuery: {
        if (talk || card) return {};
        const found = gridFor(trimmedQuery), less = found.page ? "" : Rank.subject(trimmedQuery);
        return less ? gridFor(less) : found;   // "change wallpaper", "show all apps"
    }
    readonly property bool browsing: gridQuery.page === "apps"
    readonly property bool browsingThemes: gridQuery.page === "themes"
    readonly property bool browsingEmoji: gridQuery.page === "emoji"
    readonly property string typedMode: gridQuery.mode || ""
    readonly property string galleryMode: typedMode || themeModeFilter
    readonly property string galleryFilter: gridQuery.filter || ""
    function pickMode(m) { if (typedMode) field.text = "theme"; themeModeFilter = m; }
    // How many themes each filter holds, for the words typed after "theme": the pills say it.
    readonly property var galleryCounts: {
        if (!browsingThemes) return ({ all: 0, dark: 0, light: 0 });
        const base = providers.cachedThemes.length > 0 ? providers.cachedThemes
                   : providers.rows.filter(r => String(r.id ?? "").startsWith("theme:"));
        const q = galleryFilter;
        const shown = base.filter(r => q === "" || providers.matchesQuery(r, q));
        const has = (r, m) => String(r.keywords ?? "").split(" ").includes(m);
        return { all: shown.length, dark: shown.filter(r => has(r, "dark")).length, light: shown.filter(r => has(r, "light")).length };
    }
    // Keep the two unfiltered grids alive after their first visit. Recreating
    // delegates made async icons and thumbnails flash on every round trip.
    property bool visitedThemes: false
    property bool visitedApps: false
    onBrowsingChanged: if (browsing) visitedApps = true
    // Build the first row of app tiles between interactions. Other
    // panels can then switch to Apps without decoding icons mid-frame.
    Timer {
        running: pane.appsRead && !pane.visitedApps && !pane.core.openOn
        interval: 900
        onTriggered: pane.visitedApps = true
    }
    // The same unfiltered array must stay bound across grid switches. A
    // new JS array, even with identical entries, drops every Qt delegate.
    readonly property bool filteringThemes: browsingThemes && (galleryMode !== "all" || galleryFilter !== "")
    readonly property var galleryThemes: {
        if (!filteringThemes) return visitedThemes ? providers.cachedThemes : [];
        const base = providers.cachedThemes.length > 0 ? providers.cachedThemes
                   : providers.rows.filter(r => String(r.id ?? "").startsWith("theme:"));
        const q = galleryFilter;
        const mode = galleryMode;
        if (q === "" && mode === "all") return base;
        return base.filter(r => {
            const kw = String(r.keywords ?? "").split(" ");
            if (mode === "dark" && !kw.includes("dark")) return false;
            if (mode === "light" && !kw.includes("light")) return false;
            return q === "" || providers.matchesQuery(r, q);
        });
    }
    readonly property string emojiFilter: gridQuery.emoji || ""
    readonly property var emojiItems: !emojiFilter ? providers.initialEmoji
        : providers.emojiQuery === emojiFilter ? providers.rows : []
    readonly property bool showStrip: !talk && !card && !browsing && !browsingThemes && !browsingEmoji && field.text === "" && apps.length > 0
    property int stripIndex: -1            // a tile in the row of apps is current, not a row
    // What the Palette starts runs apart from the shell: when memory runs out it can be stopped alone, before the
    // shell (Look/Apart.js, docs/tuning.md).
    function launch(argv) { Quickshell.execDetached(Apart.argv(argv)); }
    function openApp(app) {
        if (!app) return;
        if (app.id === "apps:all") { field.text = "apps"; return; }
        if (app.id === "apps:settings") { field.text = "settings"; field.cursorPosition = field.text.length; home(); return; }
        providers.remember(app.id);
        launch(app.run);
        pane.core.close();
    }

    readonly property var shownRows: talk ? [Object.assign({}, talk.row, { subtitle: talkLine(), tone: talk.tone, risk: 0 })]
        : browsing || browsingThemes || browsingEmoji ? [] : grouped(providers.rows)
    // Rows in groups, each under its name: for a search, the best match, then every kind together, the kind
    // with the better row first; for the empty Palette, the groups the providers gave. Results stack upward at the
    // bottom, so a group's name comes after its rows in this list and shows above them; at the top they run
    // downward, so the name comes first. Names are not selectable. A row's group (the app you are in, for its own
    // commands: takumi app menu) names it instead of its kind.
    readonly property var sectionNames: ({
        App: "Apps", Command: "Commands", Setting: "Settings", Theme: "Themes", Calc: "Answer", Key: "Keys",
        Get: "Get apps", Remove: "Remove apps", "Wi-Fi": "Wi-Fi networks", Bluetooth: "Bluetooth", Sound: "Sound", Display: "Displays",
        Power: "Power", Earlier: "Earlier today", Clipboard: "Clipboard", Emoji: "Emoji", Doctor: "Health",
        Firmware: "Firmware", Security: "Security", Keyboard: "Keyboards", Language: "Language", Yours: "Yours",
        Hardware: "This computer", Time: "Time", Reminder: "Reminders", Timer: "Timers", Weather: "Weather",
        Update: "Updates", Defaults: "Default apps", Reader: "Accessibility", Backup: "Backups", Phone: "Your phone",
        Nearby: "Nearby", VPN: "VPN", Firewall: "Firewall", Printer: "Printers", Scanner: "Scanners", Drive: "Drives",
        Font: "Fonts", Window: "Open windows", Intent: "Ask", Start: "Start here", Find: "Find your way", Again: "Pick up again", Topic: "Settings",
        Privacy: "App permissions"
    })
    function grouped(rows) {
        // The sentence itself is always there to ask: first when it is a question, else last (Rank.js places it).
        const clean = rows;
        if (clean.length < 2 && trimmedQuery !== "") return clean;   // one answer needs no name over it; what the empty Palette gives does
        // The names are said in the person's language (Words), as every word they read.
        const name = r => r.group ? String(r.group) : Words.tr(sectionNames[r.kind] ?? (r.kind || "More"));
        const out = [];
        let rest = clean;
        const group = (title, rows) => {
            const heading = { header: true, id: "section:" + title, title: title, total: rows.length };
            if (fromTop) out.push(heading);
            for (const r of rows) out.push(r);
            if (!fromTop) out.push(heading);
        };
        // Settings is a directory. Its first entry has no higher rank than its peers.
        if (field.text.trim() !== "" && !Rank.settingsQuery(field.text) && clean.length && clean[0].kind !== "Intent") {
            group(Words.tr("Best match"), [Object.assign({}, clean[0], { kindShown: true, kindSaid: Words.code === "" ? "" : name(clean[0]) })]);
            rest = clean.slice(1);
        }
        const order = [], byName = {};
        for (const r of rest) { const n = name(r); if (!(n in byName)) { byName[n] = []; order.push(n); } byName[n].push(r); }
        for (const n of order) group(n, byName[n].map(r => Object.assign({}, r, { kindShown: false })));
        return out;
    }
    // What a conversation is doing, in a line, for the Core at rest while it works with the Core closed.
    readonly property string workingLine: !talk || talk.ended || talk.finished ? "" : talk.step ? talk.step.prompt
                                        : (talk.note || (talk.progress ? talk.progress.words : "") || Words.tr("Working…"))
    readonly property string workingTitle: talk ? (talk.row.kind === "Intent" ? "Intent" : (talk.row.title ?? "")) : ""
    readonly property string workingIcon: talk ? (talk.row.icon ?? "cmd") : "cmd"
    readonly property int sectionCount: shownRows.filter(r => r.header).length
    property int secondsLeft: 0
    function talkLine() {
        const t = talk;
        if (t.finished) return t.done || Words.tr("Done");
        if (t.note) return t.note;
        if (t.ended) return Words.tr("That did not work");
        if (t.progress && !t.step) return t.progress.words || Words.tr("Working…");
        if (!t.step) return Words.tr("Working…");
        if (t.step.kind !== "confirm") return Words.tr("Type it, then press Enter");
        if (t.step.careful) return t.step.prompt + " · " + Words.tr("A big change");
        return t.step.deadline ? t.step.prompt + " · " + Words.tr("Goes back in {n} s", { n: secondsLeft }) : t.step.prompt;
    }
    Timer {
        id: countdown
        interval: 250; repeat: true
        running: !!pane.talk && !!pane.talk.step && !!pane.talk.step.deadline
        onTriggered: {
            const left = Math.ceil((pane.talk.step.deadline - Date.now()) / 1000);
            pane.secondsLeft = Math.max(0, left);
            if (left <= 0) pane.talk = Object.assign({}, pane.talk, { step: null });   // the command moves on by itself
        }
    }

    // As tall as what it holds: exactly the rows, the plan and the field, or the card and the field. Only
    // the empty state, which shows a hint, keeps the minimum height.
    property int talkRowHeight: Style.rowHeight   // the conversation's row grows with its words
    readonly property bool searching: field.text.trim() !== ""
    function rowHeightOf(r) {
        if (r.header) return Style.sectionHeight;
        const detailed = searching || r.id === armed || r.tone === "busy" || r.tone === "error";
        return detailed ? Style.rowHeight : Style.rowHeightCompact;
    }
    readonly property int wantedHeight: {
        if (card) return Math.min(most, Style.space(16) + cardView.implicitHeight + Style.field + Style.gap);
        if (browsing) return Math.min(most, Style.space(16) + browseHead.height + Math.max(1, Math.ceil(apps.length / Style.appColumns)) * Style.appCellFull + Style.field + Style.gap);
        if (browsingThemes) return Math.min(most, Style.space(16) + themeHead.height + Math.max(1, Math.ceil(galleryThemes.length / themeGrid.columns)) * themeGrid.cellHeight + Style.field + Style.gap);
        if (browsingEmoji) return Math.min(most, Style.space(16) + emojiHead.height + Math.max(1, Math.ceil(emojiItems.length / Style.emojiColumns)) * Style.emojiCell + Style.field + Style.gap);
        const n = list.count, plan = planRow.visible, stripHeight = showStrip ? Style.appCell + Style.space(6) : 0;
        if (n === 0) return Math.max(Style.coreOpenMin, Style.space(16) + stripHeight + (emptyHint.visible ? emptyHint.implicitHeight + Style.space(36) : 0) + Style.field + Style.gap);
        const rowsHeight = talk ? talkRowHeight + Style.rowGap + (thread.visible ? thread.height + Style.space(4) : 0)
                                  + (fingertip.visible ? fingertip.height + Style.space(12) : 0)
                         : shownRows.reduce((sum, r) => sum + pane.rowHeightOf(r) + Style.rowGap, 0);
        const h = Style.space(16) + rowsHeight + stripHeight + (plan ? Style.planRow : 0) + Style.field + Style.gap;
        // At rest, stop at a whole result instead of exposing the first few
        // pixels of the next title. Scrolling remains continuous.
        if (!talk && h > most) {
            let used = h - rowsHeight, complete = 0;
            for (const r of shownRows) {
                used += rowHeightOf(r) + Style.rowGap;
                if (used > most) break;
                if (!r.header) complete = used;
            }
            if (complete > 0) return complete;
        }
        return Math.min(most, h);
    }

    Providers {
        id: providers
        niri: pane.niri
        query: field.text
        gridOnly: suspended || pane.browsing || pane.browsingThemes
        emojiOnly: pane.browsingEmoji
        onMenuNeeded: providers.readMenu(pane.niri.focusedWindow())
        onAppsLoaded: rows => pane.showApps(rows)
    }

    // A row above risk tier 0 asks first, in place: the first Enter arms it, the second runs it.
    property string armed: ""
    // Holding Alt shows each row's Alt+number; the rest of the time the rows carry no key hints.
    property bool altHeld: false

    // A theme row that stays selected for a moment shows its theme on the shell and the Sky
    // (Theme.preview); moving to another row or closing puts yours back, unless you chose it.
    property bool keepPreview: false
    Timer {
        id: previewDwell; interval: Style.previewDwell
        onTriggered: { const r = pane.shownRows[list.currentIndex]; if (pane.active && !pane.browsingThemes && r && String(r.id).startsWith("theme:")) Theme.preview(String(r.id).slice(6)); }
    }
    Timer { id: previewSafety; interval: 5000; onTriggered: Theme.endPreview() }
    function previewCheck() {
        // A late answer for the previous query must not compete with the gallery.
        if (!active || browsingThemes) { previewDwell.stop(); return; }
        const r = shownRows[list.currentIndex];
        if (active && !talk && r && String(r.id).startsWith("theme:")) previewDwell.restart();
        else { previewDwell.stop(); Theme.endPreview(); }
    }

    // Asked for while the Palette is already open (takumi's own "core search", a row that leads to another): typed in it.
    Connections {
        target: pane.core
        function onReturnToSearch() {
            if (pane.active && (pane.browsing || pane.browsingThemes || pane.browsingEmoji)) {
                field.clear();
                providers.refresh();
                field.forceActiveFocus();
            }
        }
        function onQueryChanged() {
            if (!pane.active || pane.core.query === "" || pane.talk) return;
            field.text = pane.core.query; pane.core.query = "";
            // A requested grid is already a complete query. The typing
            // debounce would paint an empty emoji page for one or more frames.
            if (pane.browsingEmoji) providers.refresh();
            field.forceActiveFocus();
        }
    }
    onActiveChanged: {
        if (active) {
            previewSafety.stop();
            Theme.peekCache = ({});
            field.text = pane.core.query; pane.core.query = "";
            providers.resume();
            armed = ""; card = null; pinnedId = ""; altHeld = false; stripIndex = -1; themeModeFilter = "all";
            strip.pointer = Qt.point(-1, -1); browse.pointer = Qt.point(-1, -1);   // a pointer resting there takes nothing
            if (!talker.running) { talk = null; answer.text = ""; }
            home();
            const asked = pane.core.converseRow;
            if (asked) { pane.core.converseRow = null; beginTalk(asked); }
            Qt.callLater(() => { if (pane.active) (pane.talk ? answer : field).forceActiveFocus(); });
        } else {
            providers.suspend();
            card = null;
            reveal = false;
            if (!talker.running) { talk = null; answer.text = ""; }
            previewDwell.stop();
            if (keepPreview) { keepPreview = false; previewSafety.restart(); } else Theme.endPreview();
        }
    }
    onBrowsingThemesChanged: {
        if (browsingThemes) visitedThemes = true;
        else if (!keepPreview) Theme.endPreview();
    }
    Connections { target: list; function onCurrentIndexChanged() { pane.armed = ""; pane.previewCheck(); } }
    Connections {
        target: providers
        function onRowsChanged() {
            Qt.callLater(pane.previewCheck);
            if (!pane.pinnedId) return;
            const i = pane.shownRows.findIndex(r => r.id === pane.pinnedId);
            if (i >= 0) Qt.callLater(() => { list.currentIndex = i; });
        }
    }
    // The row nearest the field: the first that is not a group's name (at the top a name leads the list).
    function home() { list.currentIndex = Math.max(0, nth(0)); }
    // Headers separate groups whichever way the list grows. Land on the first result across that boundary.
    function crossGroup(step) {
        for (let i = list.currentIndex + step; i >= 0 && i < shownRows.length; i += step) {
            if (shownRows[i].header) { move(i); return; }
        }
    }
    function escapeField() {
        if (talk) talkEscape();
        else if (card) card = null;
        else if (field.text) field.text = "";
        else core.close();
    }
    onShownRowsChanged: if (fromTop) Qt.callLater(() => { if (pane.shownRows[list.currentIndex]?.header) pane.home(); })
    function move(i) {
        // A group's name is passed over, in the direction of travel.
        const step = i < list.currentIndex ? -1 : 1;
        i = Math.max(0, Math.min(list.count - 1, i));
        while (shownRows[i] && shownRows[i].header) i += step;
        if (i < 0 || i >= list.count) return;
        list.currentIndex = i;
        pinnedId = shownRows[list.currentIndex]?.id ?? "";
    }

    function nth(n) {   // the index of the nth row that is not a group's name
        for (let i = 0, seen = 0; i < shownRows.length; i++) if (!shownRows[i].header && seen++ === n) return i;
        return -1;
    }
    // Enter answers the words in the field: rows of other words are looked up again first, and a subject whose own
    // rows are on their way ("wifi") is given a quarter of a second for them. A row you moved to runs at once.
    function enter(keepOpen, deliberate) {
        if (!talk && providers.answered !== field.text) { providers.refresh(); pinnedId = ""; home(); }
        if (!talk && !pinnedId && !armed && providers.awaited()) { hold.start_(keepOpen, deliberate); return; }
        run(list.currentIndex, keepOpen, deliberate);
    }
    Timer {
        id: hold
        property string words; property bool keepOpen; property bool deliberate; property int left
        interval: 25; repeat: true
        function start_(keep, sure) { if (running) return; words = field.text; keepOpen = keep; deliberate = sure; left = 10; start(); }
        onTriggered: {
            if (!pane.active || pane.talk || pane.card || field.text !== words) { stop(); return; }
            if (!pane.pinnedId && providers.awaited() && --left > 0) return;
            stop();
            if (!pane.pinnedId) pane.home();
            pane.run(list.currentIndex, keepOpen, deliberate);
        }
    }
    // deliberate: Shift+Enter, or a press on the row itself. A row that makes a big change (risk 2) is armed
    // by Enter like any other that asks first, but only a deliberate act runs it: Enter twice is a reflex.
    function run(i, keepOpen, deliberate) {
        if (talk) { talkEnter(deliberate); return; }
        const row = shownRows[i];
        if (row && row.header) return;
        if (!row) return;
        if (row.search) { providers.remember(row.id); field.text = row.search; field.cursorPosition = field.text.length; home(); return; }
        if (row.view) { providers.remember(row.id); pane.core.open_(row.view); return; }
        if (row.converse) { beginTalk(row); return; }
        if (row.card) { openCard(row); return; }
        if (row.interactive || row.terminal) {
            providers.remember(row.id); inTerminal(row.run); pane.core.close(); return;
        }
        if ((row.risk ?? 0) > 0 && armed !== row.id) { armed = row.id; return; }
        if ((row.risk ?? 0) >= 2 && !deliberate) { if (!Style.reduceMotion) shake.restart(); return; }
        armed = "";
        providers.remember(row.id);
        if (String(row.id).startsWith("theme:")) {
            if (String(row.id).slice(6) === Theme.name) Theme.endPreview();
            else keepPreview = true;   // the new theme takes over from the preview
        }
        launch(row.run);
        if (!keepOpen) pane.core.close();
    }
    // Anything that may ask a question runs where the user can see it answer.
    function inTerminal(argv) {
        const quoted = argv.map(a => "'" + String(a).replace(/'/g, "'\\''") + "'").join(" ");
        launch(["takumi", "app", "open", "terminal", "sh", "-c", quoted + "; echo; read -p 'Enter to close' _"]);
    }

    // A conversation. The command runs with TAKUMI_CORE=1 and its stdin open; its stdout is read a line
    // at a time. One at a time: a row chosen while the last command is still ending starts after it.
    function beginTalk(row) {
        if (talker.running) { queued = row; return; }
        talk = { row: row, step: null, note: "", tone: "busy", done: "", lastLine: "", ended: false, trail: [] };
        reveal = false; answer.text = "";
        talker.command = row.run;
        talker.running = true;
        Qt.callLater(() => answer.forceActiveFocus());
    }
    property var begun: (kind, at, said) => false   // Core.qml's showBegun
    function heard(line) {
        const t = talk;
        if (!t) return;
        if (t.step?.kind === "secret") { answer.text = ""; reveal = false; }
        const sp = line.indexOf(" "), word = sp < 0 ? line : line.slice(0, sp);
        let rest = sp < 0 ? "" : line.slice(sp + 1);
        // What it was doing until now joins the thread above the row (Thread.qml): the steps so far, in order.
        if (["ask", "secret", "confirm", "decide", "note", "done", "progress"].includes(word) && t.note && t.tone === "busy" && t.note !== rest)
            t.trail = (t.trail ?? []).concat([t.note]).slice(-Style.threadSteps);
        switch (word) {
        case "ask": case "secret": case "confirm": case "decide": {
            let deadline = 0;
            const timed = word === "confirm" ? rest.match(/^(\d+) (.*)$/) : null;   // "confirm 10 Keep this?"
            if (timed) { deadline = Date.now() + Number(timed[1]) * 1000; rest = timed[2]; secondsLeft = Number(timed[1]); }
            // A question about a big change (formatting a drive, erasing settings, going back to an older system)
            // has no default: the command asks it with decide (core_decide). Enter alone does nothing; Shift+Enter
            // goes ahead. The rest of a big command's questions ("Restart now?") take Enter as any question does.
            const careful = word === "decide";
            t.step = { kind: word === "decide" ? "confirm" : word, careful: careful, prompt: rest, deadline: deadline, shown: Date.now() };
            if (t.tone !== "error") { t.note = ""; t.tone = ""; }
            if (!active) pane.core.openOn = pane.output;   // a question deserves the screen back
            Qt.callLater(() => answer.forceActiveFocus());
            break;
        }
        case "note": t.step = null; t.note = rest; t.tone = "busy"; break;
        case "wrong": t.step = null; t.note = rest; t.tone = "error"; if (!Style.reduceMotion) shake.restart(); break;
        case "began": {   // "began timer 1766557200": what it started, and when that ends
            const m = rest.match(/^(\w+) (\d+)$/);
            if (m) t.began = { kind: m[1], at: Number(m[2]) };
            return;
        }
        case "done": t.step = null; t.done = rest; break;
        case "card": t.step = null; try { t.card = JSON.parse(rest); } catch (e) { t.note = Words.tr("That did not work"); } break;
        // "progress 3 8 Touch the sensor": 3 tries of 8 counted (0 of: not known). The same count again, before it
        // is complete, is a try that did not count: misses goes up and the drawing shakes once (Fingerprint.qml).
        case "progress": {
            const m = rest.match(/^(\d+) (\d+) ?(.*)$/);
            t.step = null;
            if (!m) { t.note = line; break; }
            const n = Number(m[1]), of = Number(m[2]), was = t.progress;
            const miss = !!was && n === was.n && (of === 0 || n < of);
            t.note = ""; t.tone = "busy";
            t.progress = { n: n, of: of, words: m[3], misses: (was ? was.misses : 0) + (miss ? 1 : 0) };
            break;
        }
        default: t.step = null; t.note = Words.tr(line);   // a command's plain line, said in the language when it is a sentence the catalogues have
        }
        t.lastLine = line;
        talk = Object.assign({}, t);
        if (t.row.voice && companion && (word === "note" || !["ask", "secret", "confirm", "decide", "done", "card", "wrong", "progress"].includes(word)))
            companion.step(t.note);
    }
    // The answer leaves the field the moment it is sent, so a secret is never on screen while the
    // command works, and a wrong one is typed again from an empty field.
    function reply(text) {
        if (!talk || !talk.step) return;
        if (talk.step.deadline && Date.now() >= talk.step.deadline) return;
        answer.text = ""; reveal = false;
        talker.write(text + "\n");
        // A "no" is a choice, not a failure: if the command then stops, it ends calmly, not in red.
        talk = Object.assign({}, talk, { step: null, note: "", tone: "busy", declined: talk.step.kind === "confirm" && text === "no" });
    }
    // Finished after progress (a finger saved): Enter, or the verb under the drawing, tries it on the Lock.
    function tryFinished() { launch(["takumi", "lock"]); leaveTalk(); pane.core.close(); }
    function talkEnter(deliberate) {
        const t = talk;
        if (t.finished) { tryFinished(); return; }
        if (t.ended) { beginTalk(t.row); return; }
        if (!t.step) return;
        if (t.step.careful && !deliberate) { if (!Style.reduceMotion) shake.restart(); return; }
        // A question that just appeared ignores Enter for a moment: the Enter that started the command,
        // pressed twice, must not also answer it.
        if (Date.now() - (t.step.shown ?? 0) < Style.answerGuard) return;
        reply(t.step.kind === "confirm" ? "yes" : answer.text);
    }
    // Esc: a typed answer is cleared first; at an empty question or while the command works, it is stopped.
    // Closing the Core another way (a click outside, Super+Space) lets the command finish; a notice then
    // says how it ended, and a question brings the Core back.
    function talkEscape() {
        const t = talk;
        if (t.finished) { leaveTalk(); pane.core.close(); return; }
        if (t.ended) { leaveTalk(); return; }
        if (t.step && t.step.kind === "confirm") { reply("no"); return; }
        if (t.step && answer.text) { answer.text = ""; return; }
        stopTalk();
    }
    function stopTalk() { if (talker.running) { talker.signal(15); killer.start(); } leaveTalk(); }
    Timer { id: killer; interval: 4000; onTriggered: if (talker.running) talker.signal(9) }
    function leaveTalk() { answer.text = ""; reveal = false; talk = null; field.forceActiveFocus(); }
    function talkEnded(code) {
        killer.stop();
        answer.text = ""; reveal = false;
        const next = queued; queued = null;
        if (next) Qt.callLater(() => beginTalk(next));
        const t = talk;
        if (!t) return;
        const ok = t.done !== "" || code === 0;
        // A conversation that ends on a card (a code to keep) leaves it open in place of the rows.
        if (ok && t.card) {
            providers.remember(t.row.id);
            talk = null; answer.text = ""; cardReveal = false;
            if (!active) pane.core.openOn = pane.output;
            card = t.card;
            Qt.callLater(() => field.forceActiveFocus());
            return;
        }
        // A conversation that drew progress (a finger taken) stays open on the whole drawing, its last words under
        // it and a verb to try what it made. Closed meanwhile, it ends with a notice as any other does.
        if (ok && t.progress && active && !t.row.voice) {
            providers.remember(t.row.id);
            const of = Math.max(1, t.progress.of, t.progress.n);
            talk = Object.assign({}, t, { step: null, note: "", tone: "", finished: true, progress: Object.assign({}, t.progress, { n: of, of: of }) });
            return;
        }
        // Spoken to: the companion answers, in the capsule and aloud when spoken replies are on.
        if (t.row.voice && companion) {
            const spoke = /^(ask|secret|confirm|note|wrong|done|progress) /.test(t.lastLine);
            const said = ok ? (t.done || Words.tr("Done.")) : (t.lastLine && !spoke ? Words.tr(t.lastLine) : (t.note || Words.tr("That did not work")));
            talk = null; answer.text = "";
            if (active) pane.core.close();
            companion.answer(said, "", ok ? "happy" : t.declined ? "" : "sad", true, true);
            return;
        }
        if (ok) {
            providers.remember(t.row.id);
            if (String(t.row.id ?? "").startsWith("remove:") || String(t.row.id ?? "").startsWith("get:")) {
                providers.warmCache();
            }
            // The last sentence stays long enough to read: two seconds, and more for a longer one.
            // What it started stands in the Core at rest: closing onto that says it better than a notice in its place.
            // The assistant's answer is read, not glimpsed: here, whole, until Esc, with the way to it in Ask; or, with the
            // Core closed, in a notice that opens it.
            if (t.done && (t.row.run ?? []).slice(0, 3).join(" ") === "takumi intent ask") {
                talk = null; answer.text = ""; cardReveal = false;
                if (active) card = { kicker: t.row.title, title: "", detail: t.done, secret: "", qr: [], whole: true };
                else pane.core.offer("quote", t.row.title, t.done, "ask:", Math.min(20, Math.max(6, Math.round(t.done.length / 12))));
                Qt.callLater(() => field.forceActiveFocus());
                return;
            }
            const seen = active && !!t.began && pane.begun(t.began.kind, t.began.at, t.done);
            if (t.done && !seen) pane.core.announce(t.row.icon ?? "cmd", t.done, "", Math.min(8, Math.max(2, Math.round(t.done.length / 18))));
            talk = null; answer.text = "";
            if (active) pane.core.close();
            return;
        }
        const spoke = /^(ask|secret|confirm|note|wrong|done|progress) /.test(t.lastLine);
        const said = t.lastLine && !spoke ? Words.tr(t.lastLine) : (t.note || Words.tr("That did not work"));
        if (!active) { pane.core.notice(t.row.icon ?? "cmd", t.row.title, said, -1); talk = null; return; }
        talk = Object.assign({}, t, { step: null, note: said, tone: t.declined ? "" : "error", ended: true });
    }
    Process {
        id: talker
        environment: ({ TAKUMI_CORE: "1" })
        stdinEnabled: true
        stdout: SplitParser { onRead: line => pane.heard(line) }
        // What a command says on stderr (a missing library, a usage error) is what a failure shows.
        stderr: SplitParser { onRead: line => { if (pane.talk && line.trim()) pane.talk = Object.assign({}, pane.talk, { lastLine: line.trim() }); } }
        onExited: (exitCode, exitStatus) => pane.talkEnded(exitCode)
    }

    // A card's report goes to the clipboard through wl-copy's standard input, never its arguments.
    function copyCard() {
        copier.environment = { TAKUMI_COPY: String(pane.card.copy) };
        copier.running = true;
        cardView.copied = true;
    }
    Process { id: copier; command: ["sh", "-c", 'printf "%s" "$TAKUMI_COPY" | wl-copy >/dev/null 2>&1'] }
    function inAsk() { launch(["takumi", "ask", "open"]); card = null; pane.core.close(); }
    function openCard(row) {
        card = { kicker: "", title: row.title, detail: Words.tr("One moment…"), secretLabel: "", secret: "", qr: [] };
        cardReveal = false;
        cardProc.running = false;          // a card still being read gives way to this one
        cardProc.command = row.run;
        cardProc.running = true;
    }
    Process {
        id: cardProc
        stdout: StdioCollector {
            onStreamFinished: {
                if (!pane.card) return;
                try { pane.card = JSON.parse(this.text); }
                catch (e) { pane.card = Object.assign({}, pane.card, { detail: Words.tr("That did not work") }); }
            }
        }
    }

    ListView {
        id: list
        visible: !pane.card && !pane.browsing && !pane.browsingThemes && !pane.browsingEmoji
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: pane.fromTop ? (pane.showStrip ? strip.bottom : planRow.bottom) : parent.top
        anchors.bottom: pane.fromTop ? parent.bottom : (pane.showStrip ? strip.top : planRow.top)
        anchors.margins: Style.space(10)
        anchors.topMargin: pane.fromTop ? Style.space(6) : Style.space(10)
        anchors.bottomMargin: pane.fromTop ? Style.space(10) : Style.space(6)
        // Away from the field. A conversation keeps its row at the list's foot either way, the steps it took above
        // it (Thread.qml), so at the top the story still reads down into what it is doing now.
        verticalLayoutDirection: pane.fromTop && !pane.talk ? ListView.TopToBottom : ListView.BottomToTop
        spacing: Style.rowGap
        clip: true
        model: pane.shownRows
        currentIndex: 0
        // One even wash, and the rail as its mark: a slope this faint is a handful of colours, and each shows as a
        // stripe. It follows key repeats without waiting for a transition.
        highlight: Rectangle {
            radius: Style.rowRadius
            visible: pane.stripIndex < 0 && !(pane.shownRows[list.currentIndex]?.header ?? false)
            color: Theme.accentTint(Style.fillSelected)
            border.width: Style.hairline
            border.color: Theme.accentTint(Style.lineHair)
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                x: Style.stepTight; width: Style.hairline * 2; radius: Style.hairline
                height: Math.max(Style.body, parent.height - Style.stepRegion)
                color: Theme.accent
            }
        }
        highlightFollowsCurrentItem: true
        highlightMoveDuration: 0
        highlightMoveVelocity: -1
        highlightResizeDuration: 0
        boundsBehavior: Flickable.StopAtBounds
        delegate: ResultRow {
            width: list.width
            wrap: !!pane.talk
            onHeightChanged: if (pane.talk) pane.talkRowHeight = height
            Component.onCompleted: if (pane.talk) pane.talkRowHeight = height
            inSight: height > 0 && !pane.talk ? Math.max(0, 1 - Math.max(list.contentY - y, y + height - list.contentY - list.height, 0) / height) : 1
            compact: !pane.searching
            current: index === list.currentIndex && pane.stripIndex < 0
            counted: list.visibleArea.heightRatio < 1
            ordinal: pane.shownRows.slice(0, index).filter(r => !r.header).length
            armed: modelData.id === pane.armed
            showKey: pane.altHeld
            query: pane.talk ? "" : field.text
            // A press on a conversation's row answers it like Enter, never like Shift+Enter: the row holds the
            // question's own words, and a stray press there must not go ahead with a big change.
            onActivated: pane.talk ? pane.talkEnter(false) : pane.run(index, false, true)
        }
    }

    ListRail { flick: list; visible: list.visible && !pane.talk && list.visibleArea.heightRatio < 1 && list.count > 0 }

    // The steps a conversation has taken, oldest at the top, joined by a line that runs down into the row
    // that says what it is doing now.
    Thread {
        id: thread
        visible: !!pane.talk && !pane.card && steps.length > 0 && !fingertip.visible
        steps: pane.talk ? (pane.talk.trail ?? []) : []
        anchors { left: list.left; right: list.right; bottom: list.bottom; bottomMargin: pane.talkRowHeight + Style.rowGap + Style.space(4) }
    }

    // A conversation that counts tries (takumi security fingerprint on: "progress 3 8 …") draws them as a
    // fingertip above its row, in place of the thread: the one subject while the finger goes on the sensor. When it
    // ends in failure nothing was saved, so the drawing goes and the row says why.
    Fingerprint {
        id: fingertip
        visible: !!pane.talk && !pane.card && !!pane.talk.progress && !pane.talk.step && !pane.talk.ended
        anchors { horizontalCenter: list.horizontalCenter; bottom: list.bottom; bottomMargin: pane.talkRowHeight + Style.rowGap + Style.space(12) }
        taken: pane.talk && pane.talk.progress ? pane.talk.progress.n : 0
        needed: pane.talk && pane.talk.progress ? pane.talk.progress.of : 0
        misses: pane.talk && pane.talk.progress ? pane.talk.progress.misses : 0
        finished: !!pane.talk && !!pane.talk.finished
        onTried: pane.tryFinished()
    }

    // The apps you open most, between the rows and the field; the last tile opens the grid of every app.
    AppGrid {
        id: strip
        visible: pane.showStrip
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: planRow.top       // at the top: under the plan (the "top" state below)
        anchors.leftMargin: Style.space(10)
        anchors.rightMargin: Style.space(10)
        anchors.topMargin: Style.space(6)
        anchors.bottomMargin: Style.space(6)
        height: Style.appCell   // keep the same delegates and icon textures while hidden
        interactive: false
        apps: pane.stripApps
        selecting: pane.stripIndex >= 0
        currentIndex: pane.stripIndex
        onPointed: i => pane.stripIndex = i     // the pointer moved onto a tile: it is current, not a row
        onOpened: app => pane.openApp(app)
    }

    function gridHeight(header, shown) {
        const room = shown ? height : most;
        return Math.max(0, room - header - fieldBox.height - Style.space(16));
    }

    // "apps": every app, A to Z, in a grid that scrolls. Typing on finds one by name instead.
    Item {
        id: browseHead
        visible: pane.browsing
        anchors { left: parent.left; right: parent.right; top: pane.fromTop ? fieldBox.bottom : parent.top; leftMargin: Style.space(22); rightMargin: Style.space(22) }
        height: Style.rowHeight
        Label {
            id: browseTitle
            anchors { left: parent.left; bottom: parent.bottom; bottomMargin: Style.stepItem }
            width: Math.min(implicitWidth, Math.max(0, parent.width - browseCount.width - Style.stepItem))
            font.pixelSize: Style.subtitle; font.weight: Font.DemiBold
            text: pane.appsRead ? Words.tr("All apps") : Words.tr("Finding your apps…")
        }
        Label {
            id: browseCount
            anchors { left: browseTitle.right; leftMargin: Style.stepItem; baseline: browseTitle.baseline }
            text: pane.appsRead ? pane.apps.length : ""
            font.pixelSize: Style.caption; dim: Style.textFaint
        }
        Label {
            anchors { right: parent.right; baseline: browseTitle.baseline }
            visible: implicitWidth + Style.stepBlock <= parent.width - browseCount.x - browseCount.width
            font.pixelSize: Style.caption; dim: Style.textFaint; text: Words.tr("Type an app’s name to get a new one")
        }
    }
    AppGrid {
        id: browse
        visible: pane.browsing
        anchors { left: parent.left; right: parent.right; top: browseHead.bottom; leftMargin: Style.space(10); rightMargin: Style.space(10); }
        height: pane.gridHeight(browseHead.height, visible)
        full: true
        apps: pane.visitedApps ? pane.apps : []
        onVisibleChanged: if (visible && apps.length) {
            currentIndex = 0;
            positionViewAtBeginning();
        }
        onOpened: app => pane.openApp(app)
        onPointed: i => currentIndex = i
        onAppsChanged: currentIndex = apps.length ? 0 : -1
    }
    ListRail { flick: browse }

    // One filter over the theme gallery: its word, and a number or mark beside it, dimmer (themeHead).
    component Pill: Pressable {
        id: pill
        property bool chosen: false
        property string word: ""
        property string reading: ""     // a number or a mark beside the word, dimmer
        required property real limit
        readonly property real wanted: pillWord.implicitWidth + stat.implicitWidth + (reading ? Style.stepSnug : 0) + Style.stepGroup * 2
        width: Math.min(limit, wanted)
        height: Style.themePill; radius: Style.slotRadius
        Accessible.checked: chosen
        Accessible.role: Accessible.RadioButton
        color: chosen ? Theme.tint(Style.fillSelected) : hovered ? Theme.tint(Style.fillHover) : "transparent"
        Row {
            anchors.centerIn: parent
            spacing: Style.stepSnug
            Label { id: pillWord; anchors.verticalCenter: parent.verticalCenter; text: pill.word; font.pixelSize: Style.caption
                font.weight: Font.Normal
                width: Math.max(0, Math.min(implicitWidth, pill.width - Style.stepItem - (stat.visible ? stat.width + Style.stepSnug : 0)))
                color: pill.chosen ? Theme.foreground : Theme.withAlpha(Theme.foreground, Style.textDim) }
            Label { id: stat; anchors.verticalCenter: parent.verticalCenter; visible: pill.reading !== ""; text: pill.reading
                font.weight: Font.Normal; font.pixelSize: Style.micro; dim: Style.textDim }
        }
    }

    // "theme" / "look": the theme gallery, its filters over it. The filters are grey (the tab's one accent is the
    // ring on the theme you are on): light or dark with how many of each, and the light the sky shows.
    Item {
        id: themeHead
        visible: pane.browsingThemes
        anchors { left: parent.left; right: parent.right; top: pane.fromTop ? fieldBox.bottom : parent.top; leftMargin: Style.stepBlock + Style.stepHair; rightMargin: Style.stepBlock + Style.stepHair }
        readonly property bool stacked: modes.implicitWidth + phases.implicitWidth + Style.stepBlock > width
        // At the panel's top it stands as far in as at its sides; under the field, a small step below it.
        readonly property int lead: pane.fromTop ? Style.stepItem : Style.stepBlock + Style.stepHair
        height: lead + Style.themePill + (stacked ? Style.stepItem + Style.themePill : 0) + Style.stepSnug
        // The most a pill of a row may take: what its word needs while they all fit; past that the short ones keep
        // their words and the long ones share what is left.
        function fair(row) {
            const all = [];
            for (const pill of row.children) if (pill.wanted) all.push(pill.wanted);
            all.sort((a, b) => a - b);
            let room = width - Math.max(0, all.length - 1) * row.spacing;
            for (let i = 0; i < all.length; i++) {
                const share = Math.floor(room / (all.length - i));
                if (all[i] > share) return Math.max(1, share);
                room -= all[i];
            }
            return width;
        }

        Rectangle {
            anchors { fill: modes; margins: -Style.stepHair }
            radius: Style.slotRadius + Style.stepHair
            color: Theme.tint(Style.fillTile)
        }
        Rectangle {
            anchors { fill: phases; margins: -Style.stepHair }
            radius: Style.slotRadius + Style.stepHair
            color: Theme.tint(Style.fillTile)
        }

        Row {
            id: modes
            x: themeHead.stacked ? Math.round((parent.width - width) / 2) : 0
            y: themeHead.lead
            spacing: Style.stepHair
            Repeater {
                model: [{ id: "all", label: Words.tr("All") }, { id: "dark", label: Words.tr("Dark") }, { id: "light", label: Words.tr("Light") }]
                delegate: Pill {
                    required property var modelData
                    limit: themeHead.fair(modes)
                    chosen: pane.galleryMode === modelData.id
                    word: modelData.label
                    reading: providers.themesRead ? String(pane.galleryCounts[modelData.id] ?? "") : ""
                    accessibleName: Words.tr("{which}, {n} themes", { which: modelData.id === "all" ? Words.tr("All themes") : modelData.id === "dark" ? Words.tr("Dark themes") : Words.tr("Light themes"), n: reading })
                    onClicked: pane.pickMode(modelData.id)
                }
            }
        }
        Row {
            id: phases
            x: themeHead.stacked ? Math.round((parent.width - width) / 2) : parent.width - width
            y: themeHead.lead + (themeHead.stacked ? Style.themePill + Style.stepItem : 0)
            spacing: Style.stepHair
            // The chosen pill is what you chose: Auto while the sky follows the clock, or the phase you pinned. A
            // small mark sits under the phase showing now, so Auto never repeats its name. Resting on a phase shows
            // it; leaving puts yours back.
            Repeater {
                model: ["auto", "dawn", "day", "dusk", "night"]
                delegate: Pill {
                    id: phasePill
                    required property string modelData
                    limit: themeHead.fair(phases)
                    readonly property string nowWord: Words.tr(Theme.phaseInUse.charAt(0).toUpperCase() + Theme.phaseInUse.slice(1))
                    readonly property bool now: modelData === Theme.phaseInUse
                    chosen: modelData === Theme.phasePin
                    word: Words.tr(modelData.charAt(0).toUpperCase() + modelData.slice(1))
                    accessibleName: modelData === "auto" ? (chosen ? Words.tr("Follow the clock, in use, {phase} now", { phase: nowWord }) : Words.tr("Follow the clock"))
                                                         : (chosen ? Words.tr("Keep it {phase}, in use", { phase: word }) : Words.tr("Keep it {phase}", { phase: word }))
                    Timer {
                        interval: Style.previewDwell
                        running: phasePill.hovered && pane.active && pane.browsingThemes && phasePill.modelData !== "auto"
                        onTriggered: Theme.previewPhase(phasePill.modelData)
                    }
                    onHoveredChanged: if (!hovered && Theme.previewingPhase === modelData) Theme.endPhasePreview()
                    onClicked: { Theme.endPhasePreview(); pane.launch(["takumi", "phase", "set", modelData]); }
                    Rectangle {   // the phase the sky shows now
                        visible: phasePill.now
                        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: Style.hairline }
                        width: Style.stepTight; height: Style.stepHair; radius: height / 2
                        color: Theme.withAlpha(Theme.foreground, Style.textDim)
                    }
                }
            }
        }
    }
    ThemeGrid {
        id: themeGrid
        visible: pane.browsingThemes
        anchors { left: parent.left; right: parent.right; top: themeHead.bottom; leftMargin: Style.space(10); rightMargin: Style.space(10); }
        height: pane.gridHeight(themeHead.height, visible)
        themes: pane.galleryThemes
        onPreviewRequested: slug => { if (pane.active && pane.browsingThemes) Theme.preview(slug); }
        onChosen: row => {
            if (!row) return;
            providers.remember(row.id);
            if (String(row.id).replace(/^theme:/, "") === Theme.name) Theme.endPreview();
            else pane.keepPreview = true;
            pane.launch(row.run);
            pane.core.close();
        }
    }

    ListRail { flick: themeGrid }

    // An empty gallery says why: nothing matches the words or the filter, or no theme could be read at all.
    Column {
        id: galleryEmpty
        anchors.centerIn: themeGrid
        visible: pane.browsingThemes && pane.galleryThemes.length === 0 && providers.themesRead
        spacing: Style.space(6)
        readonly property bool none: pane.galleryCounts.all === 0 && pane.galleryFilter === ""
        Label { anchors.horizontalCenter: parent.horizontalCenter; dim: 0.72; width: Math.min(implicitWidth, pane.width - Style.space(48))
            elide: Text.ElideRight
            text: galleryEmpty.none ? Words.tr("No themes to show")
                : pane.galleryFilter !== "" ? Words.tr("No themes match “{query}”", { query: pane.galleryFilter })
                : pane.galleryMode === "dark" ? Words.tr("No dark themes") : Words.tr("No light themes") }
        Label { anchors.horizontalCenter: parent.horizontalCenter; dim: Style.textDim; font.pixelSize: Style.caption
            width: Math.min(implicitWidth, pane.width - Style.space(48)); elide: Text.ElideRight
            text: galleryEmpty.none ? Words.tr("Takumi found no theme folders to read")
                : pane.galleryFilter !== "" ? Words.tr("Try another name, or All") : Words.tr("Choose All to see every theme") }
    }

    // ":" or "emoji": visual Emoji Grid with the selected emoji's name in a single header line.
    Item {
        id: emojiHead
        visible: pane.browsingEmoji
        anchors { left: parent.left; right: parent.right; top: pane.fromTop ? fieldBox.bottom : parent.top; leftMargin: Style.space(22); rightMargin: Style.space(22) }
        height: Style.space(34)
        readonly property var curEmoji: pane.emojiItems[emojiGrid.currentIndex] ?? pane.emojiItems[0] ?? null
        Label {
            anchors { left: parent.left; bottom: parent.bottom; bottomMargin: Style.space(4) }
            micro: true; color: Theme.accent
            text: emojiHead.curEmoji ? emojiHead.curEmoji.title : Words.tr("Emoji")
        }
        Label {
            anchors { right: parent.right; bottom: parent.bottom; bottomMargin: Style.space(4) }
            font.pixelSize: Style.caption; dim: Style.textFaint
            text: Words.tr("Enter types where you were & copies")
        }
    }
    EmojiGrid {
        id: emojiGrid
        visible: pane.browsingEmoji
        anchors { left: parent.left; right: parent.right; top: emojiHead.bottom; leftMargin: Style.space(10); rightMargin: Style.space(10); }
        height: pane.gridHeight(emojiHead.height, visible)
        items: pane.emojiItems
        onVisibleChanged: if (visible && items.length) {
            currentIndex = 0;
            positionViewAtBeginning();
        }
        onItemsChanged: currentIndex = items.length ? 0 : -1
        onChosen: row => {
            if (!row) return;
            providers.remember(row.id);
            pane.launch(row.run);
            pane.core.close();
        }
    }

    Card {
        id: cardView
        visible: !!pane.card
        info: pane.card
        reveal: pane.cardReveal
        sharing: pane.niri.sharing === true
        onAskRequested: pane.inAsk()
        onCopyRequested: if (pane.card && pane.card.copy && !pane.card.secret) pane.copyCard()
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: fieldBox.top      // at the top: under the field (the "top" state below)
        anchors.margins: Style.space(10)
        height: implicitHeight
    }

    // No rows: what to do now. With nothing typed the row of apps is the answer, so this shows only when
    // that row is not there, or a search found nothing; the Palette grows to hold it (wantedHeight).
    Column {
        id: emptyHint
        anchors.centerIn: list
        visible: list.count === 0 && !pane.card && !pane.browsing && !pane.browsingThemes && !pane.browsingEmoji && (pane.searching || !pane.showStrip)
        spacing: Style.space(6)
        Label { anchors.horizontalCenter: parent.horizontalCenter; dim: 0.72; width: Math.min(implicitWidth, pane.width - Style.space(48))
            text: !pane.searching ? Words.tr("Type an app, a setting or a question")
                : providers.looking ? Words.tr("Looking for “{w}”", { w: field.text.trim() }) : Words.tr("No matches for “{query}”", { query: field.text.trim() }) }
        Label { anchors.horizontalCenter: parent.horizontalCenter; dim: Style.textDim; font.pixelSize: Style.caption
            width: Math.min(implicitWidth, pane.width - Style.space(48))
            opacity: pane.searching && providers.looking ? 0 : 1   // keeps its line, so nothing moves when it shows
            text: Words.tr("Try “wifi”, “theme” or “keys”") }
    }

    // Intent's plan, shown before you press Enter: the exact commands it would run.
    Row {
        id: planRow
        anchors.bottom: fieldBox.top      // at the top: under the field (the "top" state below)
        anchors.left: parent.left
        anchors.leftMargin: Style.space(18)
        height: visible ? Style.planRow : 0
        visible: providers.plan.length > 0 && !pane.talk && !pane.card
        spacing: Style.space(6)
        Label { micro: true; text: Words.tr("Will run"); color: Theme.accent; anchors.verticalCenter: parent.verticalCenter }
        Repeater {
            model: providers.plan
            delegate: Rectangle {
                required property var modelData
                anchors.verticalCenter: parent ? parent.verticalCenter : undefined
                width: chip.implicitWidth + Style.space(16); height: Style.space(22)
                radius: Style.space(6); color: "transparent"
                border.width: 1; border.color: Theme.accentTint(0.45)
                Label { id: chip; anchors.centerIn: parent; text: modelData; font.family: Style.monoFamily; font.weight: Font.Normal; font.pixelSize: Style.micro }
            }
        }
    }

    Rectangle {
        id: fieldBox
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom     // at the top: the top (the "top" state below)
        anchors.margins: Style.space(10)
        height: Style.field
        radius: Style.fieldRadius
        readonly property bool failed: !!pane.talk && pane.talk.tone === "error"
        readonly property bool editing: pane.active && (pane.talk ? answer.activeFocus && answer.typing : field.activeFocus)
        readonly property color light: failed ? Theme.danger : Theme.accent
        // The field has focus the whole time the Palette is open, so its lit look is its everyday look: light, not
        // loud. One even fill, a hairline of the accent and the caret say where you type. A failed step speaks up in red.
        color: failed ? Theme.withAlpha(Theme.danger, Style.fillSelected) : Theme.tint(Style.fillField)
        border.width: Style.hairline
        border.color: failed ? Theme.danger : editing ? Theme.accentTint(Style.rimTop) : Theme.tint(Style.lineHair)
        Behavior on border.color { ColorAnimation { duration: Style.recolor } }
        transform: Translate { id: shakeX }
        // A failed step: a second, softer red edge outside the input, so the text never shifts.
        Rectangle {
            anchors.fill: parent; anchors.margins: -Style.stepHair
            radius: parent.radius + Style.stepHair
            color: "transparent"
            border.width: Style.stepHair
            border.color: Theme.withAlpha(Theme.danger, Style.fillTileOn)
            opacity: fieldBox.failed ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Style.fade } }
        }
        Emblem { id: mark; visible: !pane.talk; x: Style.stepGroup; anchors.verticalCenter: parent.verticalCenter; size: Style.emblemCore }
        Icon {
            visible: !!pane.talk
            anchors.centerIn: mark
            size: Style.heading
            name: pane.talk && pane.talk.step && pane.talk.step.kind === "secret" ? "lock" : (pane.talk ? pane.talk.row.icon ?? "cmd" : "cmd")
            color: Theme.accent
        }

        TextInput {
            id: field
            visible: !pane.talk
            anchors { left: mark.right; leftMargin: Style.space(12); right: esc.left; rightMargin: Style.space(12); verticalCenter: parent.verticalCenter }
            color: Theme.foreground
            font.family: Style.uiFamily; font.pixelSize: Style.heading; font.weight: Font.Medium; font.letterSpacing: Style.heading * Style.tracking(Style.heading)
            renderType: Text.NativeRendering
            selectionColor: Theme.accentTint(Style.fillSelection)
            selectedTextColor: Theme.foreground
            // The words start a caret's width in, the placeholder's too, and the caret stands on the boundary: before
            // the first letter when the field is empty, so neither covers the other.
            leftPadding: Style.stepHair + 1     // the caret and one more
            cursorDelegate: Caret { astride: true }
            clip: true
            onTextChanged: { pane.armed = ""; pane.pinnedId = ""; pane.card = null; pane.stripIndex = -1; }
            Label { anchors.fill: parent; anchors.leftMargin: field.leftPadding; text: Words.tr("Search, or ask anything"); dim: Style.textDim; visible: !field.text && !field.preeditText; font: field.font }
            // A key let go or typed: the press of Super+Space that opened the Palette is over, so the next one is
            // new, not the key held to talk (Sources/Companion.qml).
            Keys.onReleased: event => { if (event.key === Qt.Key_Alt) pane.altHeld = false; if (pane.companion) pane.companion.keySeen(); }
            onActiveFocusChanged: if (!activeFocus) pane.altHeld = false
            Keys.onPressed: event => {
                if (Style.repeatedAction(event)) { event.accepted = true; return; }
                const alt = event.modifiers & Qt.AltModifier, ctrl = event.modifiers & Qt.ControlModifier;
                if (pane.companion && !event.isAutoRepeat) pane.companion.keySeen();
                if (event.key === Qt.Key_Alt) { pane.altHeld = true; return; }
                // The rows' Up and Down mean away from and towards the field: at the top the list runs downward, so
                // the keys turn round with it. The grids keep the arrows as drawn.
                let key = event.key;
                if (pane.fromTop && !pane.browsing && !pane.browsingThemes && !pane.browsingEmoji)
                    key = key === Qt.Key_Up ? Qt.Key_Down : key === Qt.Key_Down ? Qt.Key_Up
                        : key === Qt.Key_PageUp ? Qt.Key_PageDown : key === Qt.Key_PageDown ? Qt.Key_PageUp : key;
                switch (key) {
                case Qt.Key_Escape: pane.escapeField(); break;
                case Qt.Key_Up:                                                                  // away from the field
                    if (pane.browsing) browse.moveCurrentIndexUp();
                    else if (pane.browsingThemes) themeGrid.moveCurrentIndexUp();
                    else if (pane.browsingEmoji) emojiGrid.moveCurrentIndexUp();
                    else if (pane.stripIndex >= 0) pane.stripIndex = -1;
                    else if (ctrl && !pane.card) pane.crossGroup(1);
                    else if (!pane.card) pane.move(list.currentIndex + 1);
                    break;
                case Qt.Key_Down:
                    if (pane.browsing) browse.moveCurrentIndexDown();
                    else if (pane.browsingThemes) themeGrid.moveCurrentIndexDown();
                    else if (pane.browsingEmoji) emojiGrid.moveCurrentIndexDown();
                    else if (ctrl && !pane.card && pane.stripIndex < 0) pane.crossGroup(-1);
                    else if (pane.showStrip && pane.stripIndex < 0 && list.currentIndex <= Math.max(0, pane.nth(0))) pane.stripIndex = 0;   // from the nearest row to the apps
                    else if (!pane.card && pane.stripIndex < 0) pane.move(list.currentIndex - 1);
                    break;
                case Qt.Key_Left:
                    if (pane.browsing) browse.moveCurrentIndexLeft();
                    else if (pane.browsingThemes) themeGrid.moveCurrentIndexLeft();
                    else if (pane.browsingEmoji) emojiGrid.moveCurrentIndexLeft();
                    else if (pane.stripIndex >= 0) pane.stripIndex = Math.max(0, pane.stripIndex - 1);
                    else return;
                    break;
                case Qt.Key_Right:
                    if (pane.browsing) browse.moveCurrentIndexRight();
                    else if (pane.browsingThemes) themeGrid.moveCurrentIndexRight();
                    else if (pane.browsingEmoji) emojiGrid.moveCurrentIndexRight();
                    else if (pane.stripIndex >= 0) pane.stripIndex = Math.min(strip.count - 1, pane.stripIndex + 1);
                    else return;
                    break;
                case Qt.Key_PageUp: if (pane.browsing) browse.page(-1); else if (pane.browsingThemes) themeGrid.page(-1); else if (!pane.card) pane.move(list.currentIndex + 6); break;
                case Qt.Key_PageDown: if (pane.browsing) browse.page(1); else if (pane.browsingThemes) themeGrid.page(1); else if (!pane.card) pane.move(list.currentIndex - 6); break;
                case Qt.Key_Return: case Qt.Key_Enter:
                    if (pane.card && pane.card.whole) pane.inAsk();
                    else if (pane.card && pane.card.copy && !pane.card.secret) pane.copyCard();
                    else if (pane.card) pane.cardReveal = !pane.cardReveal;
                    else if (pane.browsing) pane.openApp(pane.apps[browse.currentIndex]);
                    else if (pane.browsingThemes) themeGrid.chosen(pane.galleryThemes[themeGrid.currentIndex]);
                    else if (pane.browsingEmoji) emojiGrid.chosen(pane.emojiItems[emojiGrid.currentIndex]);
                    else if (pane.stripIndex >= 0) pane.openApp(pane.stripApps[pane.stripIndex]);
                    else pane.enter(!!ctrl, !!(event.modifiers & Qt.ShiftModifier));
                    break;
                // Tab and Shift+Tab step through All, Dark and Light in the theme gallery.
                case Qt.Key_Tab: case Qt.Key_Backtab: {
                    if (!pane.browsingThemes) return;
                    const modes = ["all", "dark", "light"], back = event.key === Qt.Key_Backtab;
                    pane.pickMode(modes[(modes.indexOf(pane.galleryMode) + (back ? 2 : 1)) % 3]);
                    break;
                }
                case Qt.Key_U: if (!ctrl) return; field.text = ""; break;
                default:
                    if (alt && event.key >= Qt.Key_1 && event.key <= Qt.Key_9 && !pane.card) { pane.run(pane.nth(event.key - Qt.Key_1), false); break; }
                    return;
                }
                event.accepted = true;
            }
        }

        // The conversation's field: an answer, a secret shown as dots unless you choose Show, or, for a
        // yes-or-no question, just the keys to press.
        TextInput {
            id: answer
            visible: !!pane.talk
            readonly property bool typing: !!pane.talk && !!pane.talk.step && pane.talk.step.kind !== "confirm"
            anchors { left: mark.right; leftMargin: Style.space(12); right: esc.left; rightMargin: Style.space(12); verticalCenter: parent.verticalCenter }
            echoMode: pane.talk && pane.talk.step && pane.talk.step.kind === "secret" && !pane.reveal ? TextInput.Password : TextInput.Normal
            passwordCharacter: "•"
            readOnly: !typing
            color: Theme.foreground
            font.family: pane.reveal ? Style.monoFamily : Style.uiFamily
            font.pixelSize: Style.heading; font.weight: Font.Medium; font.letterSpacing: Style.heading * Style.tracking(Style.heading)
            renderType: Text.NativeRendering
            selectionColor: Theme.accentTint(Style.fillSelection)
            selectedTextColor: Theme.foreground
            leftPadding: Style.stepHair + 1     // as the query's: the caret before the first letter (field above)
            cursorDelegate: Caret { astride: true }
            clip: true
            onTextChanged: if (pane.talk && pane.talk.tone === "error" && pane.talk.step) pane.talk = Object.assign({}, pane.talk, { tone: "", note: "" })
            Label {
                anchors.fill: parent; anchors.leftMargin: answer.leftPadding; dim: Style.textFaint; visible: !answer.text; font.pixelSize: Style.heading
                text: {
                    const t = pane.talk;
                    if (!t) return "";
                    if (t.finished) return Words.tr("Enter locks the screen so you can try it · Esc closes");
                    if (t.ended) return t.declined ? Words.tr("Press Enter to start again") : Words.tr("Press Enter to try again");
                    if (t.progress && !t.step) return t.progress.words || Words.tr("Working…");
                    if (!t.step) return t.note || Words.tr("Working…");
                    if (t.step.kind === "confirm" && t.step.careful) return Words.tr("Shift+Enter to go ahead · Esc to keep things as they are");
                    return t.step.kind === "confirm" ? Words.tr("Enter for yes · Esc for no") : t.step.prompt;
                }
            }
            Keys.onPressed: event => {
                if (Style.repeatedAction(event)) { event.accepted = true; return; }
                switch (event.key) {
                case Qt.Key_Escape: pane.talkEscape(); break;
                case Qt.Key_Return: case Qt.Key_Enter: pane.talkEnter(!!(event.modifiers & Qt.ShiftModifier)); break;
                default: return;
                }
                event.accepted = true;
            }
        }

        Rectangle {
            id: esc
            readonly property bool showHide: !!pane.talk && !!pane.talk.step && pane.talk.step.kind === "secret"
            anchors { right: parent.right; rightMargin: Style.space(14); verticalCenter: parent.verticalCenter }
            width: escLabel.implicitWidth + Style.stepBlock; height: Style.emblemCore
            radius: height / 2
            // A key, quiet but legible: at rest its word alone, at the dim text level, 4.5:1. Its outline comes with
            // the pointer; Show and Hide, which only a secret has, keep theirs.
            color: keyArea.pressed ? Theme.tint(Style.fillPressed) : keyArea.containsMouse ? Theme.tint(Style.fillHover) : "transparent"
            Behavior on color { ColorAnimation { duration: Style.recolor } }
            border.width: Style.hairline
            border.color: esc.showHide ? Theme.accentTint(Math.max(0.4, Theme.keyEdge)) : keyArea.containsMouse ? Theme.tint(Theme.keyEdge) : "transparent"
            Behavior on border.color { ColorAnimation { duration: Style.recolor } }
            Accessible.role: Accessible.Button
            Accessible.name: escLabel.text
            Accessible.onPressAction: activate()
            function activate() {
                if (showHide) { pane.reveal = !pane.reveal; answer.forceActiveFocus(); }
                else pane.escapeField();
            }
            Label { id: escLabel; anchors.centerIn: parent; micro: true
                text: esc.showHide ? (pane.reveal ? Words.tr("Hide") : Words.tr("Show")) : "Esc"; color: esc.showHide ? Theme.accentText : Theme.withAlpha(Theme.foreground, Style.textMicro) }
            MouseArea {
                id: keyArea
                anchors.fill: parent; anchors.margins: -Style.space(6)
                hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                onClicked: esc.activate()
            }
        }

        // Working: a short line sweeps along the bottom of the field. Not while a drawing counts the tries: it is
        // the one thing that moves then.
        Item {
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom; leftMargin: parent.radius; rightMargin: parent.radius }
            height: 2; clip: true
            visible: pane.working && !fingertip.visible
            Rectangle {
                id: sweepBar
                width: parent.width * 0.28; height: 2; radius: 1; color: Theme.accent
                x: Style.continuousMotion ? -width : 0
                NumberAnimation on x {
                    running: pane.working && !fingertip.visible && Style.continuousMotion; loops: Animation.Infinite
                    from: -sweepBar.width; to: sweepBar.parent.width; duration: Style.sweep; easing.type: Easing.InOutQuad
                }
            }
        }
    }

    SequentialAnimation {
        id: shake
        NumberAnimation { target: shakeX; property: "x"; to: -8; duration: 50 }
        NumberAnimation { target: shakeX; property: "x"; to: 8; duration: 70 }
        NumberAnimation { target: shakeX; property: "x"; to: -5; duration: 60 }
        NumberAnimation { target: shakeX; property: "x"; to: 0; duration: 50 }
    }
}
