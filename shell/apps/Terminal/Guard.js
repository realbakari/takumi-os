.pragma library
// What a paste would do, said before it goes in (docs/terminal.md, "Pastes"). A paste is let through at once when
// it is one plain line; otherwise the terminal shows it with what stands out. The checks are honest pattern
// matches on the text itself, never a verdict on whether it is safe: they say what it asks for.

// Characters that change how text reads without being seen: zero-width marks, direction overrides (the
// "Trojan Source" trick), and control characters other than tab and line ends.
const hidden = /[\u200B-\u200F\u202A-\u202E\u2060-\u2064\u2066-\u2069\uFEFF\u0000-\u0008\u000B\u000C\u000E-\u001F\u007F]/g;

// Each: what it matches, and what it asks for (PasteCheck.qml says it in words).
const asks = [
    { re: /(^|[\s;&|(])(sudo|doas|pkexec|run0)\s/m, says: "admin" },
    { re: /\b(curl|wget|fetch)\b[^\n|]*\|\s*(sudo\s+)?(ba|z|da|fi|k)?sh\b/m, says: "web" },
    { re: /\b(curl|wget)\b[^\n|]*\|\s*(sudo\s+)?(python3?|perl|ruby|node)\b/m, says: "web" },
    { re: /base64\s+(-d|--decode)[^\n|]*\|\s*(ba|z)?sh\b/m, says: "encoded" },
    { re: /\brm\s+(-[a-zA-Z]*[rR][a-zA-Z]*f|-[a-zA-Z]*f[a-zA-Z]*[rR]|--recursive\s+--force|--force\s+--recursive)\b/m, says: "delete" },
    { re: /\b(mkfs(\.\w+)?|wipefs|shred)\b/m, says: "erase" },
    { re: /\bdd\b[^\n]*\bof=\/dev\//m, says: "disk" },
    { re: />\s*\/dev\/(sd|nvme|vd|mmcblk)/m, says: "disk" },
    { re: /\bchmod\s+(-R\s+)?[0-7]?777\b/m, says: "open" },
    { re: /:\(\)\s*\{\s*:\|:&\s*\};:/m, says: "bomb" },
    { re: /\b(eval|exec)\s+["'$(`]/m, says: "eval" },
    { re: /(^|\s)(\/etc\/(passwd|shadow|sudoers)|~\/\.ssh\/|\.ssh\/authorized_keys)/m, says: "keys" },
    { re: /\.gnupg\b|\.local\/share\/keyrings\b|\bsecret-tool\b|\bgpg\s+--export-secret/m, says: "keys" },
    { re: /\b(history\s+-c|unset\s+HISTFILE|HISTFILE=\/dev\/null)\b/m, says: "history" },
    { re: /\b(nc|ncat|socat)\b[^\n]*\s-e\s/m, says: "remote" },
    { re: /\/dev\/(tcp|udp)\//m, says: "remote" }
];

// {lines, hidden, asks: [ids…], runs, plain}: plain means it goes in without a word. bracketed: the program takes
// a paste as one (mode 2004); without it, any line end in the paste runs what came before it at once (runs).
function look(text, bracketed) {
    const lines = text.replace(/\r\n?/g, "\n").replace(/\n+$/, "").split("\n");
    const found = (text.match(hidden) || []).length;
    const said = [];
    for (const a of asks) if (a.re.test(text) && said.indexOf(a.says) < 0) said.push(a.says);
    const runs = bracketed === false && /[\r\n]/.test(text);
    return { lines: lines.length, hidden: found, asks: said, runs: runs,
             plain: lines.length <= 1 && found === 0 && said.length === 0 && !runs };
}

// The paste as it would be shown, hidden characters made visible as ⟨U+200B⟩.
function shown(text) {
    return text.replace(hidden, c => "⟨U+" + c.charCodeAt(0).toString(16).toUpperCase().padStart(4, "0") + "⟩");
}

// The same text with hidden characters taken out, for "Paste without them".
function cleaned(text) { return text.replace(hidden, ""); }
