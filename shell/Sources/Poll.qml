// Battery, volume, network and the modes you turned on (do not disturb, staying awake, the night light),
// read on an interval. One process, never overlapping; a refresh asked for mid-run runs once after it. When the network
// starts asking for a sign-in page (a hotel, a café), the page opens once (takumi wifi signin --auto).
import QtQuick
import Quickshell
import Quickshell.Io

QtObject {
    id: poll
    property int battery: -1          // -1: no battery
    property bool charging: false
    property int volume: -1
    property bool muted: false
    property bool online: true
    property string link: "none"      // wifi, wired or none
    property int signal: 0            // the Wi-Fi network in use, 0-100
    property string connectivity: "unknown"   // full, portal, limited, none or unknown
    property bool micInUse: false     // an app is recording the microphone
    property string captureApp: ""    // the name of the app capturing the microphone, camera or screen, when known
    property bool cameraInUse: false
    property bool screenInUse: false
    property bool videoUnclassified: false
    property string recorderCamera: "no"
    // Modes you turned on that change how the computer behaves: each shows a mark in the Core at rest.
    property bool dnd: false          // ~/.local/state/takumi/dnd (takumi switch dnd)
    property bool awake: false        // takumi power awake: no lock, no sleep
    property var heldBy: []           // apps holding the screen awake (takumi power screensaver), by name
    property bool nightLight: false   // the night light's wlsunset is running
    property real recordingSince: 0   // takumi screen record: when it started (epoch seconds), 0 when not
    property bool micMuted: false     // the microphone is muted (takumi audio mic)
    property string vpn: ""           // the VPN your internet goes through, by name (takumi vpn state)
    property bool vpnConnecting: false
    property int updates: 0           // updates waiting (takumi update check)
    property bool updateReady: false  // a new system is prepared: restart to use it
    property string driveOpen: ""     // a USB drive or card that is open (takumi drive)
    property bool dictating: false    // takumi voice is listening ($XDG_RUNTIME_DIR/takumi-voice)
    property real timerAt: 0          // the next running timer rings then (epoch seconds), 0 when none (reminders.tsv)
    // A focus session ($XDG_RUNTIME_DIR/takumi-focus, docs/focus.md): running, paused or ended (waiting for what
    // got done), "" when none; when it ends, seconds left while paused, and what it is for.
    property string focusState: ""
    property real focusEnds: 0
    property int focusLeft: 0
    property string focusFor: ""
    property int remote: 0            // takumi screen remote: 0 off, 1 on, 2 someone is connected
    property int recorderPid: 0       // the recorder's pid, which niri names as a capture (Niri.qml leaves it out of shares)
    readonly property bool recording: recordingSince > 0
    readonly property int bars: signal >= 67 ? 3 : signal >= 34 ? 2 : 1
    // Connected, but a sign-in page or a broken network stands in the way: the mark takes the accent.
    readonly property bool attention: link !== "none" && ["portal", "limited", "none"].includes(connectivity)
    property bool active: true

    property Process proc: Process {
        command: ["sh", "-c",
            // Every battery together, as takumi power battery reads them (lib/power.sh, power_battery). Each
            // number read is checked to be one first: an empty or odd read (a battery going away mid-read) in
            // $((...)) is a syntax error that would end the whole line, and every field would stand still.
            "num() { case \"$1\" in '' | *[!0-9]*) return 1 ;; esac; }; " +
            "b=; s=; bn=0; bc=0; be=0; bf=0; ball=1; for x in /sys/class/power_supply/BAT*; do " +
            "bcap=$(cat \"$x/capacity\" 2>/dev/null) && num \"$bcap\" || continue; [ \"$(cat \"$x/present\" 2>/dev/null)\" = 0 ] && continue; " +
            "bn=$((bn + 1)); bc=$((bc + bcap)); " +
            "case \"$(cat \"$x/status\" 2>/dev/null)\" in Discharging) s=Discharging ;; Charging) [ \"$s\" = Discharging ] || s=Charging ;; esac; " +
            "e=$(cat \"$x/energy_now\" 2>/dev/null || cat \"$x/charge_now\" 2>/dev/null); f=$(cat \"$x/energy_full\" 2>/dev/null || cat \"$x/charge_full\" 2>/dev/null); " +
            "if num \"$e\" && num \"$f\" && [ \"$f\" -gt 0 ]; then be=$((be + e)); bf=$((bf + f)); else ball=0; fi; done; " +
            "if [ \"$bn\" -gt 1 ] && [ \"$ball\" = 1 ] && [ \"$bf\" -gt 0 ]; then b=$(((be * 100 + bf / 2) / bf)); elif [ \"$bn\" -gt 0 ]; then b=$(((bc + bn / 2) / bn)); fi; " +
            "[ -n \"$b\" ] && [ \"$b\" -gt 100 ] && b=100; " +
            "v=$(wpctl get-volume @DEFAULT_AUDIO_SINK@ 2>/dev/null); " +
            "n=$(nmcli -t -f STATE,CONNECTIVITY general 2>/dev/null); " +
            "case \"$n\" in *:limited|*:none) takumi wifi signin --check 2>/dev/null && n=\"${n%%:*}:portal\" ;; esac; " +   // two networks: lib/wifi.sh
            "d=$(nmcli -t -f TYPE,STATE device 2>/dev/null); " +
            "case \"$d\" in *wifi:connected*) l=wifi ;; *ethernet:connected*) l=wired ;; *) l=none ;; esac; " +
            "g=; [ \"$l\" = wifi ] && g=$(nmcli -t -f IN-USE,SIGNAL device wifi list --rescan no 2>/dev/null | sed -n 's/^\\*://p' | head -1); " +
            "p=$(takumi audio state --privacy 2>/dev/null); " +
            "r=${XDG_RUNTIME_DIR:-$HOME/.local/state/takumi}; m=no; [ -e \"$HOME/.local/state/takumi/dnd\" ] && m=yes; " +
            "a=no; read -r ap _ 2>/dev/null < \"$r/takumi-awake\" && kill -0 \"$ap\" 2>/dev/null && a=yes; " +
            "t=no; tp=$(cat \"$r/nightlight.pid\" 2>/dev/null) && kill -0 \"$tp\" 2>/dev/null && t=yes; " +
            "k=0; kq=0; read -r kp ks _ 2>/dev/null < \"$r/takumi-recording\" && kill -0 \"$kp\" 2>/dev/null && { k=$ks; kq=$kp; }; " +
            "w=$(takumi vpn state 2>/dev/null | head -n 1); " +
            "u=$(jq -r '\"\\(.count // 0) \\(.ready // false)\"' \"$HOME/.local/state/takumi/updates.json\" 2>/dev/null); " +
            "o=$(head -n 1 \"$r/takumi-drives-open\" 2>/dev/null | tr -d '|'); " +
            "vo=no; read -r vp _ 2>/dev/null < \"$r/takumi-voice\" && kill -0 \"$vp\" 2>/dev/null && vo=yes; " +
            "ti=$(awk -F '\\t' -v now=\"$(date +%s)\" '$2 == \"timer\" && $3 > now && (m == \"\" || $3 < m) { m = $3 } END { print m + 0 }' \"$HOME/.local/state/takumi/reminders.tsv\" 2>/dev/null); " +
            "fo=$(awk -F= '$1 == \"state\" { s = $2 } $1 == \"ends\" { e = $2 } $1 == \"left\" { f = $2 } $1 == \"intention\" { sub(/^intention=/, \"\"); i = $0 } END { if (s != \"\") printf \"%s\\t%d\\t%d\\t%s\", s, e, f, i }' \"$r/takumi-focus\" 2>/dev/null | tr -d '|'); " +
            "hb=$(cut -f2 \"$r/takumi-held\" 2>/dev/null | tr -d '|' | awk 'NF && !s[$0]++' | paste -sd '\\t' -); " +
            "re=0; read -r rp _ 2>/dev/null < \"$r/takumi-remote\" && kill -0 \"$rp\" 2>/dev/null && { re=1; c=$(wayvncctl -S \"$r/takumi-remote.d/ctl\" -j client-list 2>/dev/null | jq 'if type == \"array\" then length else (.clients // [] | length) end' 2>/dev/null); [ \"${c:-0}\" -gt 0 ] 2>/dev/null && re=2; }; " +
            "printf '%s|%s|%s|%s|%s|%s|%s|%s %s %s %s %s|%s|%s|%s|%s %s %s|%s|%s\\n' \"${b:--1}\" \"${s:-}\" \"${v:-}\" \"${n:-connected:unknown}\" \"$l\" \"${g:-0}\" \"${p:-no no no}\" \"$m\" \"$a\" \"$t\" \"$k\" \"$kq\" \"$w\" \"${u:-0 false}\" \"$o\" \"$vo\" \"${ti:-0}\" \"$re\" \"$hb\" \"$fo\""]
        stdout: SplitParser {
            onRead: line => {
                const [b, s, v, n, l, g, p, modes, w, u, o, x, h, fo] = line.split("|");
                const fs = (fo ?? "").split("\t");
                poll.focusState = fs[0] ?? ""; poll.focusEnds = Number(fs[1]) || 0; poll.focusLeft = Number(fs[2]) || 0; poll.focusFor = fs[3] ?? "";
                const held = (h ?? "").split("\t").filter(a => a !== "");
                if (held.join("\t") !== poll.heldBy.join("\t")) poll.heldBy = held;
                const more = (x ?? "no 0 0").trim().split(" ");
                poll.dictating = more[0] === "yes"; if (!poll.timerNewer) poll.timerAt = Number(more[1]) || 0; poll.remote = Number(more[2]) || 0;
                const marks = (p ?? "no no no").split(" ");
                poll.micMuted = marks[2] === "yes";
                const vw = (w ?? "").trim(), sp = vw.indexOf(" ");
                poll.vpn = sp > 0 ? vw.slice(sp + 1) : ""; poll.vpnConnecting = vw.startsWith("connecting");
                const up = (u ?? "0 false").trim().split(" ");
                poll.updates = Number(up[0]) || 0; poll.updateReady = up[1] === "true";
                poll.driveOpen = (o ?? "").trim();
                const on = (modes ?? "no no no 0").split(" ");
                poll.dnd = on[0] === "yes"; poll.awake = on[1] === "yes"; poll.nightLight = on[2] === "yes";
                poll.recordingSince = Number(on[3]) || 0; poll.recorderPid = Number(on[4]) || 0;
                poll.micInUse = marks[0] === "yes"; poll.cameraInUse = marks[1] === "yes";
                poll.screenInUse = marks[3] === "yes"; poll.videoUnclassified = marks[4] === "yes";
                poll.recorderCamera = marks[5] ?? "no";
                poll.captureApp = marks.slice(6).join(" ").trim();
                poll.battery = Number(b); poll.charging = s === "Charging";
                const m = (v ?? "").match(/Volume:\s*([\d.]+)(.*MUTED)?/);
                poll.volume = m ? Math.round(Number(m[1]) * 100) : -1;
                poll.muted = !!(m && m[2]);
                const net = (n ?? "").split(":"), was = poll.connectivity;
                poll.online = (net[0] ?? "").startsWith("connected");
                poll.connectivity = net[1] || "unknown";
                poll.link = l || "none";
                poll.signal = Number(g) || 0;
                if (poll.connectivity === "portal" && was !== "portal") Quickshell.execDetached(["takumi", "wifi", "signin", "--auto"]);
            }
        }
        onExited: poll.ran()
    }
    // Event-driven watchers for PipeWire/PulseAudio and NetworkManager: triggers an immediate debounced
    // refresh on volume, mute, sink, microphone or link changes, allowing the fallback poll to relax to 30 s.
    property bool reactiveAudio: false
    property bool reactiveNet: false
    property Timer eventDebounce: Timer { interval: 150; onTriggered: poll.refresh() }
    property Process audioWatch: Process {
        running: poll.active
        command: ["sh", "-c", "command -v pactl >/dev/null && exec pactl subscribe 2>/dev/null"]
        onStarted: poll.reactiveAudio = true
        onExited: poll.reactiveAudio = false
        stdout: SplitParser {
            onRead: line => {
                if (/on (sink|source|server)/.test(line)) poll.eventDebounce.restart();
            }
        }
    }
    property Process netWatch: Process {
        running: poll.active
        command: ["sh", "-c", "command -v nmcli >/dev/null && exec nmcli monitor 2>/dev/null"]
        onStarted: poll.reactiveNet = true
        onExited: poll.reactiveNet = false
        stdout: SplitParser { onRead: line => { if (line.trim()) poll.eventDebounce.restart(); } }
    }
    property Timer timer: Timer {
        interval: (poll.reactiveAudio || poll.reactiveNet) ? 30000 : 10000
        running: poll.active; repeat: true; triggeredOnStart: true
        onTriggered: poll.refresh()
    }
    // One run at a time. A refresh asked for while one runs (a volume key, a link coming up) is not dropped: the
    // running one may have read before the change, so one more run follows it, however many were asked for.
    property bool again: false
    // A timer the Palette just started counts at once. A run already under way may have read the list before it, so what
    // that one says of timers is passed over; the run after it is believed.
    property bool timerNewer: false
    function timerStarted(at) { timerNewer = proc.running; timerAt = at; refresh(); }
    function refresh() { if (proc.running) again = true; else proc.running = true; }
    function ran() { timerNewer = false; if (again) { again = false; Qt.callLater(refresh); } }
}
