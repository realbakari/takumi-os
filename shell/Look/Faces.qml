pragma Singleton
// What an app is called and where its icon is, for everything that names or draws one (the bar, the strip's marks, the
// Palette, messages, Earlier, the Horizon; Parts/AppIcon.qml). Takumi's own drawing of an icon comes first
// (lib/theme.sh draws them into icons/Takumi): Qt reads its icon theme once, at the start, so those files are named
// here directly, and the list is read again whenever a theme is applied, which redraws them. Then the icon theme.
import QtQuick
import "./Local.js" as Local
import Quickshell
import Quickshell.Io

Singleton {
    id: faces
    readonly property string dir: Quickshell.env("HOME") + "/.local/share/icons/Takumi/scalable/apps"
    property var own: ({})
    Process {
        id: list
        running: true
        command: ["ls", faces.dir]
        stdout: StdioCollector {
            onStreamFinished: {
                const found = {};
                for (const f of this.text.split("\n")) if (f.endsWith(".svg")) found[f.slice(0, -4)] = true;
                faces.own = found;
            }
        }
    }
    Connections { target: Theme; function onIconRevisionChanged() { if (!list.running) list.running = true; } }
    // An icon as a .desktop file, a message or Earlier names it: a name, a path or an address. "" when there is none (a
    // name the icon theme lacks would draw a checkerboard, so it is asked first).
    function find(name) {
        const n = String(name ?? "");
        if (n === "") return "";
        if (own[n]) return Local.fileUrl(dir + "/" + n + ".svg");
        if (n.startsWith("/")) return Local.fileUrl(n);
        if (n.includes("://")) return n;
        return Quickshell.hasThemeIcon(n) ? Quickshell.iconPath(n, true) : "";
    }

    // ---- Whose window it is

    // The app a window belongs to, from niri's app id and its title. Takumi's own apps (shell/apps) are Quickshell
    // windows: niri knows them all as org.quickshell. Each is its takumi-*.desktop entry whose Name is the window's
    // title. One without an entry (a file in Peek) goes by its title: Quickshell is what draws it, not a name for
    // anyone to read.
    function appOf(appId, title, sharing) {
        if (appId !== "org.quickshell") return appId ?? "";
        // The terminal's other window (takumi window drop), and Files' chooser (shell/apps/chooser.qml)
        const name = title === "Drop-down" ? "Terminal" : title === "Choose in Files" ? "Files" : title;
        for (const e of DesktopEntries.applications.values) if (e.id.startsWith("takumi-") && e.name === name) return e.id;
        // A preview title can be a private filename.
        return sharing ? "takumi:Takumi" : "takumi:" + (title || "Takumi");
    }
    function entryOf(appId) { return appId && !appId.startsWith("takumi:") ? (DesktopEntries.byId(appId) ?? DesktopEntries.heuristicLookup(appId)) : null; }
    // Its icon: Takumi's own drawing, else the icon its .desktop file names, else one named like the app.
    function iconOf(appId, entry) {
        const e = entry === undefined ? entryOf(appId) : entry;
        for (const n of [e?.icon ?? "", appId ?? ""]) if (n && own[n]) return find(n);
        return find(e?.icon || appId);
    }
    // Its name. Takumi's own word for an app it ships whose name means nothing to a newcomer; Takumi's apps in the
    // person's language; others name themselves.
    readonly property var ownNames: ({ "foot": "Terminal", "footclient": "Terminal" })
    function nameOf(appId, entry) {
        const e = entry === undefined ? entryOf(appId) : entry, id = appId ?? "";
        if (ownNames[id]) return Words.tr(ownNames[id]);
        if (id.startsWith("takumi:")) return Words.tr(id.slice(7));
        return (String(e?.id ?? "").startsWith("takumi-") ? Words.tr(e.name) : e?.name) ?? plainId(id);
    }
    // The name a message's sender gave. Takumi's own senders give theirs in English, by which messages are told apart and
    // let through (docs/focus.md); it is said in the person's language wherever it is shown.
    readonly property var senders: ({ "Reminder": Words.tr("Reminder"), "Timer": Words.tr("Timer"),
        "Focus": Words.tr("Focus"), "Routines": Words.tr("Routines") })
    function sender(app) { return senders[app] ?? String(app ?? ""); }
    // An app with no .desktop file to name it: the last part of its id, capitalised ("org.mozilla.firefox" is
    // Firefox, its mark F), never the reverse-domain id itself.
    function plainId(appId) {
        const last = String(appId ?? "").split(".").filter(p => p !== "").pop() ?? "";
        const words = last.replace(/[-_]+/g, " ").trim();
        return words ? words.charAt(0).toUpperCase() + words.slice(1) : "";
    }

    // A coding agent's own icon, when its maker's app or your icon theme brought one, else "" and its name stands alone:
    // the makers let nobody else hand their logos out, so Takumi ships none and draws none (docs/workshop.md, "Limits").
    readonly property var agentIcons: ({
        claude: ["claude-code", "claude", "claude-desktop", "com.anthropic.Claude"],
        codex: ["codex", "openai-codex", "codex-desktop", "com.openai.codex"]
    })
    function agent(id) {
        for (const n of agentIcons[id] ?? []) if (Quickshell.hasThemeIcon(n)) return Quickshell.iconPath(n, true);
        return "";
    }
}
