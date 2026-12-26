// Runs providers for the query, debounced, and merges rows by weighted score. Fast static catalogues
// (apps, commands, keys, themes) are cached once per Core session and filtered synchronously in JS for
// zero-latency typing; dynamic topic providers are gated by query relevance so keystrokes never fan out
// into dozens of redundant processes. A generation counter drops late results. The app you are in brings its own
// commands (readMenu): read once per window, kept, and filtered like the catalogues. See docs/palette.md.
import QtQuick
import Quickshell
import Quickshell.Io
import "../Look"
import "../Hands"
import "../Look/Rank.js" as Rank

QtObject {
    id: providers
    required property var niri
    property string query: ""
    property bool gridOnly: false          // apps and themes read their catalogues directly
    property bool emojiOnly: false
    property var initialEmoji: []
    // A quick return should keep the same rows and height while the
    // providers recheck. Never carry a window title into screen sharing.
    property var homeRows: []
    property double homeAt: 0
    // A background recheck belongs to this privacy context, not the
    // current page. Only its own query may update the visible results.
    property int homeEpoch: 0
    property Timer homeRead: Timer {
        interval: 160
        property int ticket
        onTriggered: if (ticket === providers.generation || Date.now() - providers.homeAt >= 7500)
            providers.readHome(ticket, true)
    }
    property Connections privacy: Connections {
        target: providers.niri
        function onSharingChanged() {
            providers.homeRead.stop();
            providers.homeEpoch++;
            providers.homeRows = [];
            providers.homeAt = 0;
            if (!providers.gridOnly && !providers.emojiOnly) providers.refresh();
        }
    }
    property string emojiQuery: ""
    property var rows: []
    property var acc: []                   // this query's rows so far, before ranking
    property var plan: []
    property int generation: 0
    property var topics: []
    Component.onCompleted: {
        warmCache("apps");   // ready for the first opening, shared with the grid
        start({ kind: "Topic", weight: 1 }, ["takumi", "palette", "index", "topics"], -1, r => {
            topics = r;
            if (Rank.settingsQuery(query)) refresh();
        });
    }

    // In-memory session caches for static catalogues (warmed when the Core opens).
    property var cache: ({ apps: [], commands: [], keys: [], themes: [] })
    property var warming: ({})
    signal appsLoaded(var rows)
    // Whether an answer may still come: only when it is false is "No matches" true.
    property int running: 0
    readonly property bool looking: running > 0 || debounce.running
    property bool themesRead: false        // the themes catalogue came back once, empty or not: the gallery can say "none"
    property var cachedThemes: []  // unrelated catalogue replies must not rebuild the gallery

    function fold(s) { return Rank.fold(s); }
    // Every word somewhere in the row, or its title a near miss ("firfox", "vsc"): Look/Rank.js, tested by test/logic.
    function matchesQuery(row, q) { return Rank.matches(row, q); }
    function hasAny(l, list) {
        const words = l.split(/\s+/);
        return list.some(k => l.includes(k) || words.some(w => w.length >= 2 && k.startsWith(w)));
    }

    // Dynamic providers gated by domain relevance so ordinary searches stay instant and jitter-free.
    readonly property string undoWord: Words.tr("Undo").toLowerCase()
    readonly property string letGoWord: Words.tr("Let go").toLowerCase()   // the right button on a reading opens the Palette with it
    readonly property var builtin: [
        { kind: "App",       weight: 1.0,  appIcons: true, cached: "apps",     cmd: q => ["takumi", "palette", "index", "apps", q] },
        { kind: "Command",   weight: 0.8,  icon: "cmd",    cached: "commands", cmd: q => ["takumi", "palette", "index", "commands", q] },
        { kind: "Theme",     weight: 0.7,  icon: "sun",    cached: "themes",   cmd: q => ["takumi", "palette", "index", "themes", q] },
        { kind: "Key",       weight: 0.75, icon: "cmd",    cached: "keys",     cmd: q => ["takumi", "palette", "index", "keys", q] },
        { kind: "Calc",      weight: 1.1,  icon: "eq",     cmd: q => ["takumi", "palette", "index", "calc", q],
          accept: (q, l) => /^[0-9\s().+*/%^-]+$/.test(q) && /\d/.test(q) },
        { kind: "Get",       weight: 0.7,  icon: "down",   cmd: q => ["takumi", "palette", "index", "shelf", q],
          accept: (q, l) => q.length >= 2 },
        { kind: "Wi-Fi",     weight: 0.9,  icon: "wifi",   cmd: q => ["takumi", "palette", "index", "wifi", q],
          accept: (q, l) => q.length >= 3 && hasAny(l, ["wifi", "wi-fi", "wireless", "network", "internet", "share", "hotspot", "hotel", "cafe", "portal", "forget", "hidden", "ssid"]) },
        // Everyday settings, each its own provider: commands/palette/<name> <query> (docs/palette.md).
        { kind: "Bluetooth", weight: 0.9,  icon: "bt",     cmd: q => ["takumi", "palette", "bluetooth", q],
          accept: (q, l) => q.length >= 2 && hasAny(l, ["bluetooth", "bt", "pair", "headphone", "airpod", "earbud", "speaker", "mouse", "keyboard", "connect", "device"]) },
        { kind: "Sound",     weight: 0.9,  icon: "vol",    cmd: q => ["takumi", "palette", "sound", q],
          accept: (q, l) => q.length >= 2 && hasAny(l, ["sound", "audio", "volume", "mute", "speaker", "headphone", "mic", "microphone", "input", "output", "studio", "tuning", "media", "player"]) },
        { kind: "Display",   weight: 0.9,  icon: "display", cmd: q => ["takumi", "palette", "display", q],
          accept: (q, l) => q.length >= 2 && hasAny(l, ["display", "screen", "monitor", "bright", "night", "warm", "scale", "bigger", "smaller", "text", "font", "size", "resolution", "refresh", "hz", "mirror", "projector", "rotate", "zoom"]) },
        { kind: "Power",     weight: 0.9,  icon: "bolt",   cmd: q => ["takumi", "palette", "power", q],
          accept: (q, l) => q.length >= 2 && hasAny(l, ["power", "battery", "sleep", "suspend", "awake", "caffeine", "lid", "charge", "limit", "profile", "saver", "performance", "balanced", "idle", "shut", "restart", "reboot", "log"]) },
        { kind: "Earlier",   weight: 0.85, icon: "bell",   appIcons: true, cmd: q => ["takumi", "palette", "earlier", q],
          accept: (q, l) => q.length >= 3 && (hasAny(l, ["earlier", "notice", "notification", "message", "missed", "history", "alert", "crash", "restore", "get back", "lost file", "activity"])
              // A moment of the day, or a day by its name: commands/palette/earlier reads it.
              || /^(today|yesterday|tonight|this (morning|afternoon|evening)|last [a-z]+day|(mon|tues|wednes|thurs|fri|satur|sun)day|\d+ days? ago|\d{1,2}([:.]\d{2})? ?(am|pm)|noon|midnight)( |$)/.test(l)) },
        { kind: "Clipboard", weight: 0.95, icon: "edit",   cmd: q => ["takumi", "palette", "clipboard", q],
          accept: (q, l) => q.length >= 3 && hasAny(l, ["clipboard", "paste", "copied", "copy", "history", "clip"]) },
        { kind: "Emoji",     weight: 0.9,  icon: "cmd",    cmd: q => ["takumi", "palette", "emoji", q],
          accept: (q, l) => q.startsWith(":") || q.length >= 3 },
        { kind: "Doctor",    weight: 0.85, icon: "pulse",  cmd: q => ["takumi", "palette", "doctor", q],
          accept: (q, l) => q.length >= 3 && hasAny(l, ["doctor", "check", "health", "wrong", "broken", "fix", "repair", "problem", "issue", "trouble", "slow", "update"]) },
        { kind: "Firmware",  weight: 0.8,  icon: "chip",   cmd: q => ["takumi", "palette", "firmware", q],
          accept: (q, l) => q.length >= 3 && hasAny(l, ["firmware", "bios", "uefi", "fwupd", "update"]) },
        // Which apps may use the camera, your location and screenshots; Enter forgets an answer (docs/approvals.md).
        { kind: "Privacy",   weight: 0.95, icon: "shield", cmd: q => ["takumi", "palette", "privacy", q],
          accept: (q, l) => q.length >= 3 && hasAny(l, ["privacy", "permission", "permissions", "camera", "webcam", "microphone", "mic", "location", "screenshot", "screenshots"]) },
        // Settings' Apps page: get, remove, default apps, open at login, every app; for "app" alone.
        { kind: "Apps",      weight: 1.0,  icon: "apps",   cmd: q => ["takumi", "palette", "applications", q],
          accept: (q, l) => ["app", "app settings", "apps settings", "application settings"].includes(l) },
        { kind: "Security",  weight: 0.85, icon: "lock",   cmd: q => ["takumi", "palette", "security", q],
          accept: (q, l) => q.length >= 3 && hasAny(l, ["security", "privacy", "finger", "fingerprint", "biometric", "lock", "encrypt", "disk", "recovery", "secure", "boot", "password", "passphrase", "firewall"]) },
        { kind: "Keyboard",  weight: 0.85, icon: "keyboard", cmd: q => ["takumi", "palette", "keyboards", q],
          accept: (q, l) => q.length >= 3 && hasAny(l, ["keyboard", "layout", "input", "touchpad", "mouse", "pointer", "scroll", "natural", "repeat", "tap", "harmony", "caps", "backlight", "dictat", "voice"]) },
        { kind: "Language",  weight: 0.85, icon: "globe",  cmd: q => ["takumi", "palette", "language", q],
          accept: (q, l) => q.length >= 3 && hasAny(l, ["language", "locale", "region", "english", "japanese", "french", "german", "spanish", "chinese", "korean", "translate"]) },
        { kind: "Hardware",  weight: 0.85, icon: "chip",   cmd: q => ["takumi", "palette", "hardware", q],
          accept: (q, l) => q.length >= 3 && hasAny(l, ["hardware", "about", "computer", "spec", "cpu", "gpu", "ram", "memory", "model", "quirk", "laptop", "thunderbolt", "dock"]) },
        // The people you keep: a person by name, an email to them, their number (docs/people.md).
        { kind: "People",    weight: 0.9,  icon: "person", cmd: q => ["takumi", "palette", "people", q],
          accept: (q, l) => q.length >= 2 },
        // A login's password or sign-in code, copied by its name; the rows hold names only (docs/vault.md).
        { kind: "Vault",     weight: 0.9,  icon: "lock",   cmd: q => ["takumi", "palette", "vault", q],
          accept: (q, l) => q.length >= 3 },
        // A note by its title or its text, and "note buy stamps" written down as a new one (docs/notes.md).
        { kind: "Notes",     weight: 0.9,  icon: "edit",   cmd: q => ["takumi", "palette", "notes", q],
          accept: (q, l) => q.length >= 3 },
        // A table by its name, opened in Grid (docs/grid.md).
        { kind: "Grid",      weight: 0.9,  icon: "table",  cmd: q => ["takumi", "palette", "grid", q],
          accept: (q, l) => q.length >= 3 },
        // What is on today, tomorrow or this week, and an event by its title; a row opens Calendar at its day (docs/calendar.md).
        { kind: "Calendar",  weight: 0.9,  icon: "calendar", cmd: q => ["takumi", "palette", "calendar", q],
          accept: (q, l) => q.length >= 3 },
        { kind: "Focus",     weight: 0.95, icon: "leaf",   cmd: q => ["takumi", "palette", "focus", q],
          accept: (q, l) => q.length >= 3 && hasAny(l, ["focus", "deep work", "concentrate", "pomodoro", "do not disturb", "dnd", "quiet"]) },
        { kind: "Time",      weight: 0.9,  icon: "clock",  cmd: q => ["takumi", "palette", "time", q],
          accept: (q, l) => q.length >= 2 && hasAny(l, ["time", "clock", "zone", "timezone", "city", "weather", "timer", "remind", "reminder", "alarm", "12", "24", "hour", "date", "update", "upgrade", "software"]) },
        // What the Core at rest keeps to glance at (docs/shell.md, "Readings you keep").
        { kind: "Capsule",   weight: 0.95, icon: "pin",    cmd: q => ["takumi", "palette", "readings", q],
          accept: (q, l) => q.length >= 3 && hasAny(l, ["capsule", "core", "reading", "readings", "keep", "glance", "pin", "weather", "limit", "limits", "claude", "codex", "headphone"]) || l.startsWith(letGoWord) },
        { kind: "Defaults",  weight: 0.85, icon: "globe",  cmd: q => ["takumi", "palette", "defaults", q],
          accept: (q, l) => q.length >= 3 && hasAny(l, ["default", "browser", "terminal", "editor", "files", "mail", "video", "music", "table", "csv", "tsv", "open with"]) },
        { kind: "Quit",      weight: 0.9,  icon: "cross",  appIcons: true, cmd: q => ["takumi", "palette", "quit", q],
          accept: (q, l) => q.length >= 3 && hasAny(l, ["quit", "force", "kill", "stuck", "frozen", "restart", "close", "hang"]) },
        { kind: "Remote",    weight: 0.9,  icon: "person", cmd: q => ["takumi", "palette", "remote", q],
          accept: (q, l) => q.length >= 3 && hasAny(l, ["remote", "help", "share screen", "vnc", "assist"]) },
        { kind: "Files",     weight: 0.95, icon: "doc",    cmd: q => ["takumi", "palette", "files", q],
          accept: (q, l) => /^(sign|trim|cut|shorten) \S/.test(l) },
        // Hands (docs/hands.md): "Lend a hand" starts it; while it is on, Stop Hands and, when paused, Go on.
        { kind: "Hands",     weight: 1.0,  icon: "pointer", cmd: q => ["takumi", "palette", "hands", q],
          accept: (q, l) => q.length >= 3 && hasAny(l, ["hand", "hands", "lend", "take over", "do it for me", "show me how", "stop", "claude", "codex"]) },
        // What was changed today and can go back, whoever changed it (docs/undo.md).
        { kind: "Undo",      weight: 1.0,  icon: "history", cmd: q => ["takumi", "palette", "undo", q],
          accept: (q, l) => q.length >= 3 && hasAny(l, ["undo", "put back", "take back", "revert", "mistake"]) || l.startsWith(undoWord) },
        { kind: "Recording", weight: 1.0,  icon: "video",  cmd: q => ["takumi", "palette", "recording", q],
          accept: (q, l) => q.length >= 3 && hasAny(l, ["stop", "record", "recording", "finish"]) },
        { kind: "Reset",     weight: 0.85, icon: "restart", cmd: q => ["takumi", "palette", "settings", q],
          accept: (q, l) => q.length >= 3 && hasAny(l, ["reset", "restore", "factory", "erase", "wipe", "settings"]) },
        { kind: "Login",     weight: 0.85, icon: "play",   appIcons: true, cmd: q => ["takumi", "palette", "login", q],
          accept: (q, l) => q.length >= 3 && hasAny(l, ["login", "startup", "autostart", "start at", "open at"]) },
        { kind: "Backup",    weight: 0.85, icon: "history", cmd: q => ["takumi", "palette", "backup", q],
          accept: (q, l) => q.length >= 3 && hasAny(l, ["backup", "restore", "cloud", "drive", "dropbox", "onedrive", "rclone", "snapshot", "sync"]) },
        { kind: "Phone",     weight: 0.85, icon: "phone",  cmd: q => ["takumi", "palette", "phone", q],
          accept: (q, l) => q.length >= 3 && hasAny(l, ["phone", "android", "iphone", "nearby", "send", "share", "localsend", "kde"]) },
        { kind: "VPN",       weight: 0.9,  icon: "shield", cmd: q => ["takumi", "palette", "vpn", q],
          accept: (q, l) => q.length >= 2 && hasAny(l, ["vpn", "wireguard", "tailscale", "taildrop", "tailnet", "mullvad", "firewall", "ufw", "ssh", "port", "block", "allow"]) },
        { kind: "Printer",   weight: 0.85, icon: "printer", cmd: q => ["takumi", "palette", "printer", q],
          accept: (q, l) => q.length >= 3 && hasAny(l, ["print", "printer", "scan", "scanner", "cups", "paper"]) },
        { kind: "Drive",     weight: 0.85, icon: "usb",    cmd: q => ["takumi", "palette", "drives", q],
          accept: (q, l) => q.length >= 3 && hasAny(l, ["drive", "usb", "eject", "disk", "mount", "unmount", "card", "sd", "format", "stick"]) },
        { kind: "Font",      weight: 0.8,  icon: "type",   cmd: q => ["takumi", "palette", "fonts", q],
          accept: (q, l) => q.length >= 3 && hasAny(l, ["font", "typeface", "mono", "inter", "jetbrains", "fira", "plex", "nerd", "iosevka", "roboto", "hack", "cascadia", "ubuntu"]) },
        { kind: "Windows",   weight: 0.88, icon: "apps",   cmd: q => ["takumi", "palette", "windows", q],
          accept: (q, l) => q.length >= 3 && hasAny(l, ["tab", "tabs", "workspace", "corner", "overview", "glass", "blur", "transparen", "translucent", "frosted", "share", "sharing", "present", "meeting", "zoom meeting", "stream", "cast", "tablet", "stylus", "wacom", "always open", "name this"]) },
        // What the guide says, for a question and for "help printer" (docs/palette.md); a row opens the guide there.
        { kind: "Guide",     weight: 0.95, icon: "info",   cmd: q => ["takumi", "palette", "guide", q],
          accept: (q, l) => /^(how|why|where|what|when|which|can|help|guide) \S{2}/.test(l) || /\S \S.*\?$/.test(l) },
        { kind: "Yours",     weight: 0.9,  icon: "cmd",    cmd: q => ["sh", "-c", 'for p in "$HOME"/.config/takumi/palette/*; do [ -x "$p" ] && "$p" "$1"; done', "_", q],
          accept: (q, l) => q.length >= 2 }
    ]

    // The app you are in: its own commands, under its name (takumi app menu rows: its .desktop file's actions and
    // the menu it shares on the session bus). Asked for once per window and kept; asked again each time the Core
    // opens on that window, the kept rows showing meanwhile, so a menu that changed is right a moment later. The
    // empty Palette shows its actions and, when it shares a menu, a Menu row; "menu" lists every command; any
    // other search finds them by their words like any row.
    readonly property var menuProvider: ({ kind: "Menu", weight: 1.0, icon: "cmd", appIcons: true })
    readonly property var menuWords: ["menu", "menus", "menu bar", "menubar", "app menu"]
    property var menuCache: ({})
    property var menuRows: []
    property int menuWindow: -1
    property var readingMenus: ({})
    signal menuNeeded()
    property bool needsMenu: true
    function readMenu(w) {
        menuWindow = w ? w.id : -1;
        menuRows = w ? (menuCache[w.id] ?? []) : [];
        // Windows that closed take their rows with them.
        const kept = {};
        for (const x of niri.windows) if (menuCache[x.id]) kept[x.id] = menuCache[x.id];
        menuCache = kept;
        if (!w || !w.app_id || readingMenus[w.id]) return;
        const win = w.id;
        readingMenus[win] = true;
        start(menuProvider, ["takumi", "app", "menu", "rows", String(w.app_id), String(w.pid ?? 0)], -1, out => {
            delete readingMenus[win];
            if (!niri.windows.some(x => x.id === win)) return;
            menuCache[win] = out;
            if (win !== menuWindow) return;
            menuRows = out;
            if (gridOnly || emojiOnly || Rank.settingsQuery(query)) return;
            // In place of the kept rows, without asking the other providers again.
            const q = query.trim();
            if (menuOnly(fold(q))) { refresh(); return; }
            acc = acc.filter(r => r.provider !== "Menu").concat(menuFor(q));
            rows = rank(acc);
        });
    }
    function isAction(r) { return String(r.id ?? "").indexOf(":action:") > 0; }
    // "menu" alone, while the app shares one: its commands and nothing else.
    function menuOnly(l) { return menuWords.includes(l) && menuRows.some(r => isAction(r) || !!r.search); }
    // The app's rows for a query: its actions and the Menu row when nothing is typed, else the commands it matches.
    function menuFor(q) {
        if (q === "") return menuRows.filter(r => isAction(r) || !!r.search);
        if (menuOnly(fold(q))) return menuRows.filter(r => !r.search);
        return menuRows.filter(r => !r.search && matchesQuery(r, q));
    }

    property var history: ({})
    readonly property string historyPath: Quickshell.env("HOME") + "/.local/state/takumi/palette/history"

    // What is kept in memory answers every letter at once (refresh(true)); the providers that are processes are asked
    // when the typing rests.
    property Timer debounce: Timer {
        interval: 40
        onTriggered: if (providers.local === providers.generation && !providers.gridOnly && !providers.emojiOnly) providers.ask(); else providers.refresh()
    }
    property int local: -1                 // the generation whose rows from memory already stand
    property string answered: ""           // the words the rows answer: Enter never runs a row of other words (Open.qml)
    property var waits: ({})               // which provider is still to answer, by its kind, for which generation
    // Whether the subject typed is one whose own provider has not answered yet: "wifi" waits for the networks.
    function awaited() {
        const l = fold(query.trim()).replace(/-/g, "");
        return l !== "" && builtin.some(p => {
            const kind = fold(p.kind).replace(/-/g, "");
            return !p.cached && (kind === l || kind + "s" === l) && (debounce.running || waits[p.kind] === generation);
        });
    }
    property Connections previewSettings: Connections {
        target: Style
        function onIntentPreviewChanged() {
            if (!Style.intentPreview) {
                providers.planTimer.stop();
                providers.planProc.running = false;
                providers.plan = [];
            }
        }
    }
    property Timer planTimer: Timer { interval: 600; onTriggered: providers.fetchPlan() }
    onQueryChanged: {
        // A reply during the debounce belongs to the previous query.
        generation++;
        const q = query.trim();
        if (Rank.settingsQuery(q)) { debounce.stop(); refresh(); }
        else if (suspended || gridOnly || emojiOnly || q === "" || q.startsWith(":")) debounce.restart();
        else refresh(true);
        plan = [];
        if (Style.intentPreview && query.trim().split(/\s+/).length >= 3) planTimer.restart(); else planTimer.stop();
    }

    // Prepare the first visit off the input path once startup settles.
    property Timer idleWarm: Timer {
        running: true
        interval: 1500
        onTriggered: {
            if (!providers.lastWarm) providers.warmForOpening();
            if (providers.suspended && !providers.initialEmoji.length) {
                const prov = providers.builtin.find(p => p.kind === "Emoji");
                if (prov) providers.start(prov, prov.cmd(":"), -1, rows => {
                    if (!providers.initialEmoji.length && rows.length)
                        providers.initialEmoji = Rank.rank(rows, ":", providers.history);
                });
            }
        }
    }
    // Once populated, recheck after the first frames. A passing visit
    // should not launch four processes while the next panel is opening.
    property Timer recheck: Timer { interval: 160; onTriggered: providers.warmForOpening() }
    function checkCatalogues() {
        if (cache.apps.length && cache.commands.length && cache.keys.length && cachedThemes.length)
            recheck.restart();
        else warmForOpening();
    }
    property double lastWarm: 0
    function warmForOpening() {
        const now = Date.now();
        if (now >= lastWarm && now - lastWarm < 5000 && cache.commands.length && cache.keys.length && cachedThemes.length) {
            warmCache("apps");
            return;
        }
        lastWarm = now;
        warmCache();
    }
    // onActiveChanged can run before a binding to pane.active sees its
    // new value. Enable results here before the very first lookup.
    property bool suspended: true
    function resume() {
        suspended = false;
        checkCatalogues();
        refresh();
    }
    function suspend() {
        suspended = true;
        needsMenu = true;
        generation++;
        debounce.stop();
        recheck.stop();
        planTimer.stop();
        planProc.running = false;
        plan = [];
    }
    function warmCache(only) {
        for (const prov of builtin) {
            const key = prov.cached;
            if (!key || (only && key !== only) || warming[key]) continue;
            warming[key] = true;
            start(prov, prov.cmd(""), -1, rows => {
                providers.warming[key] = false;
                if (key === "themes") providers.themesRead = true;
                const previous = providers.cache[key];
                if (key === "apps" && !rows.length) { providers.appsLoaded([]); return; }
                if (previous.length === rows.length && JSON.stringify(rows) === JSON.stringify(previous)) return;
                providers.cache[key] = rows;
                providers.toLearn = providers.toLearn.concat(rows); providers.learner.start();
                if (key === "apps") providers.appsLoaded(rows);
                if (key === "themes") providers.cachedThemes = rows.filter(r => String(r.id ?? "").startsWith("theme:"));
                providers.arrived(prov, rows);
            });
        }
    }

    // A new catalogue is read a few rows at a time (Rank.learn), so the first letter typed does not wait for all of it.
    property var toLearn: []
    property Timer learner: Timer {
        interval: 8; repeat: true
        onTriggered: {
            for (const r of providers.toLearn.splice(0, 12)) Rank.learn(r);
            if (!providers.toLearn.length) stop();
        }
    }

    // A list that comes in while words are already typed joins the answer; nothing else is asked again.
    function arrived(prov, all) {
        if (gridOnly || emojiOnly || debounce.running) return;
        const q = query.trim();
        if (q === "" || q.startsWith(":") || Rank.settingsQuery(q) || menuOnly(fold(q))) return;
        let found = all.filter(r => fits(r, q));
        if (!found.length && Rank.subject(q)) found = all.filter(r => fits(r, Rank.subject(q)));
        acc = acc.filter(x => x.provider !== prov.kind).concat(found);
        rows = rank(acc);
    }

    function readHome(gen, showingCached) {
        const epoch = ++homeEpoch;
        const ticket = showingCached ? -1 : gen;
        const batches = [];
        const shared = niri.sharing === true;
        let pending = shared ? 1 : 3;
        const keep = slot => r => {
            if (epoch !== homeEpoch || (!showingCached && generation !== gen) || shared !== (niri.sharing === true)) return;
            batches[slot] = r;
            if (--pending !== 0) return;
            // Completion order must not move tied results or replace
            // identical delegates when two processes trade places.
            const result = [].concat(...batches);
            homeAt = Date.now();
            if (showingCached && JSON.stringify(homeRows) === JSON.stringify(result)) return;
            homeRows = result;
            if (generation !== gen) return;
            acc = menuFor("").concat(result);
            rows = rank(acc);
        };
        start({ kind: "Start", weight: 1.0, icon: "cmd" }, ["takumi", "palette", "index", "start", ""], ticket, keep(0));
        if (!shared) start({ kind: "Earlier", weight: 0.85, icon: "bell", appIcons: true }, ["takumi", "palette", "earlier", ""], ticket, keep(1));
        if (!shared) start({ kind: "Again", weight: 1.0, icon: "history", appIcons: true }, ["takumi", "palette", "again", ""], ticket, keep(2));
    }

    // quick: only what is in memory now, the processes when the typing rests (debounce).
    function refresh(quick) {
        debounce.stop();   // opening with words already typed is one lookup
        generation++;
        answered = query;
        emojiQuery = "";
        if (gridOnly) {
            acc = []; rows = [];
            planTimer.stop();
            return;
        }
        const q = query.trim(), gen = generation, l = fold(q);
        if (!emojiOnly && !q.startsWith(":") && needsMenu) { needsMenu = false; menuNeeded(); }
        // A settings request has a fixed destination. Never replace it with
        // a shortcut hint or a reset command while local providers load.
        if (Rank.settingsQuery(q)) {
            acc = topics;
            rows = topics;
            return;
        }
        // Empty: the first week's "Start here" rows, if any, what you were in, and what apps said today.
        if (q === "") {
            // The app you are in: its actions and the way to its menu, under its name.
            const age = Date.now() - homeAt;
            const recent = age >= 0 && age < 15000;
            acc = menuFor("").concat(recent ? homeRows : []);
            rows = rank(acc);
            if (recent) { homeRead.ticket = gen; if (!homeRead.running) homeRead.start(); }
            else { homeRead.stop(); readHome(gen); }
            return;
        }
        // All spellings of the emoji grid have the same exclusive provider.
        // Reuse its unfiltered page without caching what the person typed.
        if (emojiOnly || q.startsWith(":")) {
            const firstPage = [":", "emoji", "emojis", "symbols"].includes(l);
            if (firstPage && initialEmoji.length) {
                acc = initialEmoji; rows = acc; emojiQuery = q.toLowerCase();
                return;
            }
            acc = []; rows = [];
            const prov = builtin.find(p => p.kind === "Emoji");
            if (prov) start(prov, prov.cmd(q), gen, r => {
                acc = r; rows = rank(acc);
                if (firstPage) initialEmoji = rows;
                emojiQuery = q.toLowerCase();
            });
            return;
        }
        // "menu": every command of the app you are in, in its menu's order, when it shares a menu.
        if (menuOnly(l)) { acc = menuFor(q); rows = rank(acc); return; }
        let first = menuFor(q);
        // Windows: answered from the niri service, no process, with spatial workspace & column badge.
        for (const w of niri.windows) {
            const app = Faces.appOf(w.app_id, w.title, niri.sharing);
            const name = Faces.nameOf(app);
            const title = !niri.sharing && w.title ? Words.tr(w.title) : name;
            if (!fold(title + " " + (w.app_id ?? "")).includes(l)) continue;
            const ws = niri.workspaces.find(x => x.id === w.workspace_id);
            const col = w.layout?.pos_in_scrolling_layout ? Words.tr("column {n}", { n: w.layout.pos_in_scrolling_layout[0] }) : (w.is_floating ? Words.tr("floating") : "");
            const loc = [ws ? Words.tr("Workspace {n}", { n: ws.idx }) : "", col, name !== title ? name : ""].filter(s => s).join(" · ");
            first.push({ id: "win:" + w.id, title: title, subtitle: loc, appIcon: Faces.iconOf(app), icon: "globe", kind: "Window", score: 1.0,
                       run: ["niri", "msg", "action", "focus-window", "--id", String(w.id)] });
        }
        // Intent & Agent Cockpit quick jump when searching cockpit / agent / transcript.
        if (hasAny(l, ["cockpit", "agent", "transcript", "mcp"])) {
            first.push({ id: "core:cockpit", title: Words.tr("What Ask and your agents did"), subtitle: Words.tr("Each request and what it changed, and who may do what"), icon: "pulse", kind: "Setting", score: 0.95,
                       view: "cockpit", run: ["true"] });
        }
        // Instant synchronous results from the cached static catalogues (apps, commands, keys, themes).
        for (const prov of builtin) {
            if (!prov.cached) continue;
            for (const r of cache[prov.cached] ?? []) if (fits(r, q)) first.push(r);
        }
        // Nothing holds every word: "make text bigger" is asked again as "text bigger" (Rank.subject).
        const less = first.length ? "" : Rank.subject(q);
        if (less) for (const prov of builtin) if (prov.cached) for (const r of cache[prov.cached] ?? []) if (fits(r, less)) first.push(r);
        // While Hands is on, what you type is first of all for it: "Tell Hands: …" runs takumi hands tell.
        if (HandsState.shown && l === "hands")
            first.push({ id: "hands:session", title: Words.tr("Hands"), subtitle: HandsState.provider,
                         icon: "pointer", kind: "Hands", score: 100, steady: true, keywords: q, view: "hands" });
        else if (HandsState.shown && !["hands setup", "set up hands", "setup hands"].includes(l)) {
            const action = HandsState.action(q, "typed");
            first.push({ id: "hands:tell", title: action.title || Words.tr("Tell Hands: {words}", { words: q }),
                         subtitle: HandsState.provider, icon: action.icon, kind: "Hands", score: 100, steady: true, keywords: q, run: action.run });
        }
        // A sentence: Intent's row, asked as a conversation in the Core (takumi intent ask, docs/intent.md).
        if (q.includes(" ")) first.push({ id: "intent:" + q, title: q, subtitle: Words.tr("Ask the assistant"), icon: "quote", kind: "Intent", score: 0.3, converse: true, run: ["takumi", "intent", "ask", q] });
        acc = first; rows = rank(acc);
        if (quick) { local = generation; debounce.restart(); }
        else ask();
    }
    function ask() {
        const q = query.trim(), l = fold(q), gen = generation;
        // Dynamic providers: only launch those whose domain matches the query (the cached ones join when they are read, `arrived`).
        for (const prov of builtin) {
            if (niri.sharing && ["Earlier", "Clipboard"].includes(prov.kind)) continue;
            if (prov.cached || (prov.accept && !prov.accept(q, l))) continue;
            waits[prov.kind] = gen;
            start(prov, prov.cmd(q), gen, r => {
                delete waits[prov.kind];
                const more = r.filter(x => bigChangeFits(x, q));
                if (more.length) { acc = acc.concat(more); rows = rank(acc); }   // nothing found moves nothing
                refreshLater(prov, r, gen);
            });
        }
    }
    // A row that makes a big change (risk 2: erase this computer, update, Secure Boot) answers only to the words of
    // its title and its keywords, never to its subtitle: "wifi" does not find Erase this computer for its "saved
    // Wi-Fi". Every other row answers to all three (Rank.matches).
    function bigChangeFits(r, q) {
        const own = { title: r.title, keywords: r.keywords, kind: r.kind }, less = Rank.subject(q);
        return !(Number(r.risk) >= 2) || Rank.matches(own, q) || (less !== "" && Rank.matches(own, less));
    }
    function fits(r, q) { return matchesQuery(r, q) && bigChangeFits(r, q); }

    // A provider whose rows ask for it runs again after the shortest `refresh` among them, as long as the
    // query has not changed; its new rows replace its old ones in place.
    function refreshLater(prov, r, gen) {
        const secs = Math.min(...r.map(x => Number(x.refresh) || Infinity));
        if (!isFinite(secs) || secs <= 0) return;
        const t = refreshTimer.createObject(providers, { interval: secs * 1000, kind: prov.kind, gen: gen });
        t.start();
    }
    property Component refreshTimer: Component {
        Timer {
            property string kind; property int gen
            onTriggered: { if (gen === providers.generation) providers.rerun(kind, gen); destroy(); }
        }
    }
    function rerun(kind, gen) {
        const prov = builtin.find(p => p.kind === kind), q = query.trim();
        if (!prov || q === "") return;
        start(prov, prov.cmd(q), gen, r => { acc = acc.filter(x => x.provider !== kind).concat(r.filter(x => bigChangeFits(x, q))); rows = rank(acc); refreshLater(prov, r, gen); });
    }

    function start(prov, cmd, gen, done) {
        const proc = procComponent.createObject(providers, { command: cmd });
        running++;
        proc.exited.connect(() => {
            running--;
            if (gen === -1 || gen === generation) done(proc.buf.map(r => shaped(prov, r)));
            proc.destroy();
        });
        proc.running = true;
    }
    // A provider's row as the Palette draws it: its kind, its stroke icon or its app's, its score by the weight.
    // A command writes its rows in English: a sentence of Takumi's is said in your language here, and the English
    // still finds it. One word alone may be a network's or a file's name, so it stays as it came. A line made of
    // parts, "In use · Claude, paid for by your API key", is said part by part.
    function said(text) {
        if (typeof text !== "string" || !/[ …]/.test(text)) return text;
        const whole = Words.tr(text);
        return whole !== text ? whole : text.split(" · ").map(part => /[ …]/.test(part) ? Words.tr(part) : part).join(" · ");
    }
    function shaped(prov, r) {
        const title = said(r.title);
        return Object.assign({}, r, title === r.title ? {} : { title: title, keywords: (r.keywords ?? "") + " " + r.title },
            r.subtitle ? { subtitle: said(r.subtitle) } : {}, {
            provider: prov.kind,
            kind: r.kind ?? prov.kind,
            terminal: r.terminal ?? false,
            icon: r.glyph ?? prov.icon ?? "cmd",
            appIcon: !prov.appIcons ? "" : r.icon || (r.app ? Faces.iconOf(r.app) : ""),
            score: (r.score ?? 0.5) * prov.weight
        });
    }
    property Component procComponent: Component {
        Process { property var buf: []; stdout: SplitParser { onRead: line => { try { buf.push(JSON.parse(line)); } catch (e) {} } } }
    }

    // The boosts, the kind's lift and the picks are in Look/Rank.js, where test/logic checks them.
    function rank(list) { return Rank.rank(list, query, history); }

    function fetchPlan() {
        if (gridOnly || emojiOnly || !Style.intentPreview) return;
        planProc.running = false;
        planProc.gen = generation;
        planProc.command = ["takumi", "intent", "--plan", query.trim()];
        planProc.running = true;
    }
    property Process planProc: Process {
        property int gen: 0
        stdout: StdioCollector {
            onStreamFinished: {
                if (!Style.intentPreview || providers.planProc.gen !== providers.generation) return;
                try { const p = JSON.parse(this.text); if (Array.isArray(p)) providers.plan = p.map(String).slice(0, 4); } catch (e) {}
            }
        }
    }

    function remember(id) {
        if (String(id).startsWith("intent:")) return;
        history[id] = (history[id] ?? 0) + 1;
        saver.command = ["sh", "-c", 'mkdir -p "$(dirname "$1")" && printf "%s\\n" "$2" >> "$1"', "_", historyPath, id];
        saver.running = true;
    }
    property Process saver: Process {}
    property Process loader: Process {
        running: true
        command: ["sh", "-c", 'cat "$1" 2>/dev/null | sort | uniq -c', "_", providers.historyPath]
        stdout: SplitParser { onRead: line => { const m = line.trim().match(/^(\d+) (.*)$/); if (m) providers.history[m[2]] = Number(m[1]); } }
    }
}
