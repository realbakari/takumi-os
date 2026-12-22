.pragma library
// The terminal's sixteen colours from the theme, and how it says a time. See docs/terminal.md.

// 0–7 and their bright twins 8–15, as programs ask for them. On a light theme "black" is the darkest ink and
// "white" the ground's own surface, so text a program draws in either stays readable.
function ansi(T) {
    const light = T.mode === "light";
    const bright = c => light ? Qt.darker(c, 1.12) : Qt.lighter(c, 1.12);
    return [light ? T.foreground : T.surface, T.red, T.green, T.yellow, T.blue, T.magenta, T.cyan, light ? T.muted : T.tint(0.78),
            T.muted, bright(T.red), bright(T.green), bright(T.yellow), bright(T.blue), bright(T.magenta), bright(T.cyan),
            light ? T.surface : T.foreground];
}

// How long a command took, in the fewest words: 8 ms, 2.4 s, 3 min 4 s, 1 h 2 min. W: the shell's Words.
function span(ms, W) {
    if (ms === undefined || ms < 0) return "";
    if (ms < 1000) return Math.round(ms) + " ms";
    if (ms < 10000) return W.tr("{n} s", { n: W.figure(ms / 1000, 1) });
    const s = Math.round(ms / 1000);
    if (s < 60) return W.tr("{n} s", { n: s });
    if (s < 3600) return W.tr("{m} min {s} s", { m: Math.floor(s / 60), s: s % 60 });
    return W.tr("{h} h {m} min", { h: Math.floor(s / 3600), m: Math.floor(s % 3600 / 60) });
}

// A running command's clock: 0:07, 12:40, 1:02:09.
function clock(ms) {
    const s = Math.max(0, Math.floor(ms / 1000));
    const two = n => (n < 10 ? "0" : "") + n;
    return s < 3600 ? Math.floor(s / 60) + ":" + two(s % 60) : Math.floor(s / 3600) + ":" + two(Math.floor(s % 3600 / 60)) + ":" + two(s % 60);
}

// A folder as people say it: ~ for home.
function home(path, h) {
    if (h && (path === h || path.indexOf(h + "/") === 0)) return "~" + path.slice(h.length);
    return path;
}

// A folder short enough for a tab: its last two parts ("~/Work/site" stays, "/usr/share/fonts/TTF" is "…/fonts/TTF").
function short(path) {
    const parts = path.split("/").filter(p => p !== "");
    const deep = parts[0] === "~" ? parts.length - 1 : parts.length;
    if (deep <= 2) return path;
    return "…/" + parts.slice(-2).join("/");
}

// What a command reaches beyond this user: "root" for sudo, doas, run0 and pkexec; the host for ssh and mosh;
// "" otherwise. Read from the command as typed, so it holds only while that command runs.
function reach(command) {
    const words = (command || "").trim().split(/\s+/);
    if (!words[0]) return "";
    if (["sudo", "doas", "run0", "pkexec"].indexOf(words[0]) >= 0) return "root";
    if (words[0] === "ssh" || words[0] === "mosh") {
        const valued = "bcDEeFIiJLlmOoPpQRSWw";
        for (let i = 1; i < words.length; i++) {
            const w = words[i];
            if (w === "--") return words[i + 1] || "";
            if (w[0] === "-") { if (w.length === 2 && valued.indexOf(w[1]) >= 0) i++; continue; }
            return w.replace(/^[^@]*@/, "").replace(/^ssh:\/\//, "").replace(/[:\/].*$/, "");
        }
    }
    return "";
}

// A sandbox: the system and your home only to read, no network, its own processes (it sees and can signal none of
// yours, and gets its own /proc), its own /tmp and /run (no way to your desktop, your sound or your keyring), and one
// folder to write in. bubblewrap's own words: https://github.com/containers/bubblewrap
// Not --new-session: it would take job control from the shell, and the only terminal it could type into (TIOCSTI)
// is its own, which nothing outside the sandbox reads; the session drops its clipboard writes and notices.
function sandbox(dir, shell) {
    return ["bwrap", "--ro-bind", "/", "/", "--dev", "/dev", "--unshare-pid", "--proc", "/proc", "--tmpfs", "/tmp", "--tmpfs", "/run",
            "--bind", dir, dir, "--chdir", dir, "--unshare-net", "--unshare-ipc", "--unshare-uts", "--die-with-parent",
            "--setenv", "HISTFILE", dir + "/.history", "--setenv", "TAKUMI_SANDBOX", "1", "--unsetenv", "WAYLAND_DISPLAY",
            "--unsetenv", "DISPLAY", "--unsetenv", "DBUS_SESSION_BUS_ADDRESS", "--unsetenv", "SSH_AUTH_SOCK", "--", shell, "-i"];
}
