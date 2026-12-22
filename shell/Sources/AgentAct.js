.pragma library
// What an agent's request does, in words, for the card the Core shows (Sources/Approvals.qml, docs/approvals.md):
// "Claude Code wants to turn Bluetooth off", from the command's summary in its ABOUT block and the line it would
// run. Whether it can be put back is Look/Undo.js's to say (D15). Plain JavaScript; test/approvals runs it
// under node.

// The words of a takumi line, quotes taken off: "takumi wifi forget 'Café Wi-Fi'" is takumi, wifi, forget, Café Wi-Fi.
function words(line) {
    var out = [], re = /'([^']*)'|"((?:[^"\\]|\\.)*)"|(\S+)/g, m;
    while ((m = re.exec(String(line || ""))) !== null) out.push(m[1] !== undefined ? m[1] : m[2] !== undefined ? m[2].replace(/\\(.)/g, "$1") : m[3]);
    return out;
}

// The manifest's key for a line: "switch bluetooth", or "firewall main" for a group's own command.
function key(line, manifest) {
    var w = words(line);
    if (w[0] === "takumi") w = w.slice(1);
    if (!w.length) return "";
    if (w.length > 1 && manifest[w[0] + " " + w[1]]) return w[0] + " " + w[1];
    return manifest[w[0] + " main"] ? w[0] + " main" : "";
}

// The arguments of a line: what is left of it after its command.
function args(line, manifest) {
    var w = words(line);
    if (w[0] === "takumi") w = w.slice(1);
    return w.slice(w.length > 1 && manifest[w[0] + " " + w[1]] ? 2 : 1);
}

// The act as the end of "… wants to": the summary up to its first pause, its first letter small unless the
// word is a name ("Bluetooth"), "on or off" made the one the line asks for.
function act(entry, line) {
    if (!entry) return "";
    var s = String(entry.summary || entry.title || "").split(/[:;(]|, | — /)[0].trim().replace(/\.$/, "");
    if (!s) return "";
    var w = words(line), last = w.length > 3 ? w[w.length - 1] : "";
    if (/\bon or off\b/.test(s) && (last === "on" || last === "off")) s = s.replace(/\bon or off\b/, last);
    var first = s.split(" ")[0];
    if (first.slice(1) === first.slice(1).toLowerCase()) s = s.charAt(0).toLowerCase() + s.slice(1);
    return s;
}

if (typeof module !== "undefined") module.exports = { words: words, key: key, act: act, args: args };
