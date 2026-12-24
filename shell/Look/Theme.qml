pragma Singleton
// Colours. Reads the palette takumi theme render writes for the current theme and phase.
// Tints are alphas of the foreground, so kiln (light) and void (black) use the same numbers.
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: theme
    property color accent:     "#5ad7ff"
    property color background: "#0b0f14"
    property color surface:    "#111821"
    property color foreground: "#d9e2ec"
    property color muted:      "#5c6b7a"
    property color red:        "#ff6b81"
    property color yellow:     "#ffd166"
    property color green:      "#7ee787"
    property color cyan:       "#5ad7ff"
    property color blue:       "#6ea8fe"
    property color magenta:    "#c792ea"
    // Colour is a signal. The accent says "look here" or "selected"; these two say the rest, and nothing
    // else is coloured. danger: it failed, or it destroys work. waiting: it waits on you (low battery,
    // something to approve or answer, a request declined).
    // Made from the palette by takumi theme render (theme_roles in lib/theme.sh): text on an accent or red fill
    // at 4.5:1, the alphas at which secondary and faint text still read at 4.5:1 in this theme and phase, and
    // the accent and red as text (a link, a red "Remove"), moved toward the foreground until they read.
    property color accentInk: "#0b0f14"
    property color dangerInk: "#0b0f14"
    property color accentText: accent
    property color dangerText: red
    property color waitingText: yellow
    property real textDim:   0.78
    property real textFaint: 0.59
    // The outline of a key that must be seen, at 3:1 on a field (theme_roles key_edge): the Palette's Esc.
    property real keyEdge: 0.62
    // High contrast (Kuro, Shiro: takumi switch contrast): the fitted values above all ask for more, and the
    // hairlines round things are lines to see (theme_roles line_hair).
    property bool highContrast: false
    property real lineHair: 0.11
    readonly property color danger:  red
    readonly property color waiting: yellow
    // A code a phone camera reads (sharing Wi-Fi) is dark on light in every theme and phase, so these
    // two never follow the palette.
    readonly property color codePaper: "#ffffff"
    readonly property color codeInk:   "#14161b"
    property string mode:  "dark"
    property string phase: "day"
    property string name:  "ion"
    property string title: "Ion"     // words: a theme's name, as its theme.toml gives it ([meta] title)
    property string previewWallpaper: ""
    property real horizon: 0         // where the theme's own picture has its horizon, a share of its height; 0 when it has none
    // The phase you chose: "auto" while the sky follows the clock, or the phase you pinned (takumi phase set),
    // read from ~/.config/takumi/phase.toml's [override]. `phase` is the one showing now either way.
    property string phasePin: "auto"
    property string phaseInUse: "day"     // `phase`, but never a phase only being looked at
    property FileView phaseFile: FileView {
        path: Quickshell.env("HOME") + "/.config/takumi/phase.toml"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            const m = text().match(/^\[override\][^\[]*?^phase\s*=\s*"(dawn|day|dusk|night|auto)"/m);
            theme.phasePin = m ? m[1] : "auto";
        }
        onLoadFailed: theme.phasePin = "auto"
    }
    // Bumped once per applied file, so painters (the Sky) repaint once, not once per colour.
    property int revision: 0
    // Only the apply command regenerates icons. Browsing colours leaves the icon cache intact.
    property int iconRevision: 0
    property int peekSerial: 0
    property string iconStamp: ""
    property FileView icons: FileView {
        path: Quickshell.env("HOME") + "/.local/share/icons/Takumi/.takumi"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            if (theme.iconStamp === text()) return;
            theme.iconStamp = text();
            theme.iconRevision++;
        }
    }
    property bool solid: false
    readonly property bool glassAllowed: !solid && !highContrast
    property FileView material: FileView {
        path: Quickshell.env("HOME") + "/.config/takumi/glass"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        blockLoading: true
        Component.onCompleted: text()
        onLoaded: theme.solid = text().trim() === "off"
        onLoadFailed: theme.solid = false
    }

    function tint(alpha) { return Qt.rgba(foreground.r, foreground.g, foreground.b, alpha); }
    function accentTint(alpha) { return Qt.rgba(accent.r, accent.g, accent.b, alpha); }
    function withAlpha(c, a) { return Qt.rgba(c.r, c.g, c.b, a); }
    function hex(c) { const h = v => Math.round(v * 255).toString(16).padStart(2, "0"); return "#" + h(c.r) + h(c.g) + h(c.b); }

    // The login screen runs as the greeter user and reads a copy of your theme (commands/greeter/main).
    readonly property string path: Quickshell.env("TAKUMI_THEME_FILE") || (Quickshell.env("HOME") + "/.local/state/takumi/look/palette.toml")
    readonly property string repoThemesDir: Quickshell.shellDir + "/../themes"   // Qt.resolvedUrl gives one dead address for what is outside the shell
    property Timer reloadRetry: Timer { interval: 150; onTriggered: theme.file.reload() }
    property FileView file: FileView {
        path: theme.path
        watchChanges: true
        printErrors: false
        blockLoading: true          // the first frame must already be in the right colours, so it is asked for at once
        Component.onCompleted: text()
        onFileChanged: reload()
        onLoaded: { theme.reloadRetry.stop(); theme.apply(text()); }
        onLoadFailed: theme.reloadRetry.restart()
    }
    function reload() {
        // The palette watcher may already have delivered the new look. A late
        // apply must not clear a preview that the user has since started.
        icons.reload();
        material.reload();
        file.reload();
    }

    // A look at another theme or phase before choosing it: the Palette calls preview(name) or
    // previewPhase(phase) while browsing, and endPreview() when leaving. Both shell colours and the Sky
    // change live; apps are recoloured only when chosen.
    property string previewing: ""
    property string previewingPhase: ""
    // Fitted colours, scoped to one opening of the Palette. Never cache an
    // interrupted render or a fallback from a raw theme file.
    property var peekCache: ({})
    function preview(targetName) {
        if (!/^[a-z0-9-]+$/.test(targetName) || targetName === previewing) return;
        if (targetName === name && !previewingPhase) { endPreview(); return; }
        previewing = targetName;
        runPeek(targetName, previewingPhase || theme.phaseInUse);
    }
    function previewPhase(targetPhase) {
        if (!["dawn", "day", "dusk", "night"].includes(targetPhase) || targetPhase === previewingPhase) return;
        const target = previewing !== "" ? previewing : theme.name;
        previewing = target;
        previewingPhase = targetPhase;
        runPeek(target, targetPhase);
    }
    function runPeek(targetName, targetPhase) {
        peekSerial++;
        peek.running = false;
        const cached = peekCache[targetName + "/" + targetPhase];
        if (cached) {
            previewWallpaper = cached.wallpaper;
            apply(cached.palette, true);
            return;
        }
        peek.command = [
            "sh", "-c",
            't=""; for d in "$HOME/.config/takumi/themes" /usr/share/takumi/themes "$3"; do [ -f "$d/$1/theme.toml" ] && { t="$d/$1"; break; }; done; ' +
            '[ -n "$t" ] || exit 0; ' +
            'bg=""; for cand in "$t/skies/$2".* "$t/skies/default".*; do [ -f "$cand" ] || continue; ' +
            'case "$cand" in *.[Pp][Nn][Gg]|*.[Jj][Pp][Gg]|*.[Jj][Pp][Ee][Gg]|*.[Ww][Ee][Bb][Pp]|*.[Bb][Mm][Pp]) bg=$cand; break ;; esac; done; ' +
            'printf "%s\\n" "$4"; printf "__TAKUMI_WP__=%s\\n" "$bg"; ' +
            // The palette as render makes it, fitted roles and the phase's refits included; the raw file only
            // when render cannot run.
            'o="${XDG_RUNTIME_DIR:-/tmp}/takumi/peek/$1-$2"; ' +
            'if TAKUMI_RENDER_OUT="$o" TAKUMI_RENDER_PALETTE_ONLY=1 takumi theme render "$1" "$2" >/dev/null 2>&1; then cat "$o/palette.toml"; else cat "$t/theme.toml"; fi',
            "_", targetName, targetPhase, theme.repoThemesDir, String(peekSerial)
        ];
        peek.running = true;
    }
    // The pointer left a phase it was showing: back to the phase in use, keeping a theme being looked at.
    function endPhasePreview() {
        if (previewingPhase === "") return;
        previewingPhase = "";
        if (previewing === "" || previewing === name) { endPreview(); return; }
        runPeek(previewing, phaseInUse);
    }
    function endPreview() { if (previewing === "" && previewingPhase === "") return; peek.running = false; previewing = ""; previewingPhase = ""; previewWallpaper = ""; file.reload(); }
    property Process peek: Process {
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = this.text.split("\n");
                if (theme.previewing === "" || lines.shift() !== String(theme.peekSerial)) return;
                const activePhase = theme.previewingPhase || theme.phaseInUse;
                const out = {}; let sect = "", wp = "";
                for (const line of lines) {
                    if (line.startsWith("__TAKUMI_WP__=")) { wp = line.slice(14).trim(); continue; }
                    const s = line.match(/^\[([a-z.]+)\]/);
                    if (s) { sect = s[1]; continue; }
                    const m = line.match(/^([a-z_]+)\s*=\s*"([^"]*)"/);
                    if (!m) continue;
                    if (sect === "look") out[m[1]] = m[2];
                    else if (sect === "palette" && !(m[1] in out)) out[m[1]] = m[2];
                    else if (sect === "phase." + activePhase) out[m[1]] = m[2];
                    else if (sect === "meta" && (m[1] === "mode" || m[1] === "horizon")) out[m[1]] = m[2];
                }
                if (!out.accent) return;
                const complete = out.name === theme.previewing && out.phase === activePhase && !!out.text_faint;
                out.phase = activePhase;
                const palette = Object.keys(out).map(k => k + ' = "' + out[k] + '"').join("\n");
                if (complete) theme.peekCache[theme.previewing + "/" + activePhase] = { wallpaper: wp, palette: palette };
                theme.previewWallpaper = wp;
                // Phase keys win over the palette whichever comes first in the file.
                theme.apply(palette, true);
            }
        }
    }
    function apply(text, isPreview) {
        const next = {};
        for (const line of text.split("\n")) {
            const m = line.match(/^([a-z_]+)\s*=\s*"([^"]*)"/);
            if (m) next[m[1]] = m[2];
        }
        // The file changed under a preview. A theme was chosen (the file names another theme than the one in use):
        // the choice ends the preview at once, whichever theme was on show, and the Sky plays its opening now.
        // Only the same theme's new phase waits for endPreview to reload it.
        if (!isPreview && previewing !== "") {
            if (next.name === name && next.name !== previewing) return;
            previewing = ""; previewingPhase = ""; previewWallpaper = "";
        }
        const ok = s => /^#[0-9a-fA-F]{6}$/.test(s ?? "");
        if (ok(next.accent))     accent = next.accent;
        if (ok(next.background)) background = next.background;
        if (ok(next.surface))    surface = next.surface;
        if (ok(next.foreground)) foreground = next.foreground;
        if (ok(next.muted))      muted = next.muted;
        if (ok(next.red))        red = next.red;
        if (ok(next.yellow))     yellow = next.yellow;
        if (ok(next.green))      green = next.green;
        if (ok(next.cyan))       cyan = next.cyan;
        if (ok(next.blue))       blue = next.blue;
        if (ok(next.magenta))    magenta = next.magenta;
        // A palette without the fitted roles (an old render, a raw theme.toml) falls back to the defaults.
        const alpha = s => { const v = Number(s); return v >= 0.5 && v <= 1 ? v : NaN; };
        accentInk = ok(next.on_accent) ? next.on_accent : background;
        dangerInk = ok(next.on_danger) ? next.on_danger : background;
        accentText = ok(next.text_accent) ? next.text_accent : accent;
        dangerText = ok(next.text_danger) ? next.text_danger : red;
        waitingText = ok(next.text_waiting) ? next.text_waiting : yellow;
        textDim = alpha(next.text_dim) || 0.78;
        textFaint = alpha(next.text_faint) || 0.59;
        keyEdge = (Number(next.key_edge) >= 0.3 && Number(next.key_edge) <= 1) ? Number(next.key_edge) : 0.62;
        highContrast = next.contrast === "high";
        lineHair = Number(next.line_hair) >= 0.05 && Number(next.line_hair) <= 1 ? Number(next.line_hair) : 0.11;
        const line = Number(next.horizon); horizon = line > 0 && line < 1 ? line : 0;
        if (next.mode)  mode = next.mode;
        if (next.phase) phase = next.phase;
        if (next.phase && !isPreview) phaseInUse = next.phase;
        if (next.name && !isPreview)  name = next.name;
        if (!isPreview) title = next.title || next.name || title;
        revision++;
    }
}
