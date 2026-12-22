.pragma library
// How a change goes back, as its command says it (the `undo:` lines of its ABOUT block and what it notes as it runs;
// lib/undo.sh, docs/undo.md), read once for every card: Ask's steps, the Core's questions, Horizon and Earlier.
// says() reads a label the same way lib/undo.sh's undo_says does; test/undo runs the same table through both.
// Plain JavaScript, checked under node.

// The words of a takumi line, quotes taken off: "takumi wifi forget 'Café Wi-Fi'" is takumi, wifi, forget, Café Wi-Fi.
function words(line) {
    var out = [], re = /'([^']*)'|"((?:[^"\\]|\\.)*)"|(\S+)/g, m;
    while ((m = re.exec(String(line || ""))) !== null) out.push(m[1] !== undefined ? m[1] : m[2] !== undefined ? m[2].replace(/\\(.)/g, "$1") : m[3]);
    return out;
}

// says(<undo: lines>, <arguments>): {how, line, stays}. how is back, part, hand, never, nothing, or "" without a label.
function says(label, args) {
    var a = args || [], plain = null, fits = null;
    String(label || "").split("\n").forEach(function (l) {
        if (l === "") return;
        var m = l.match(/^([A-Za-z0-9-]+(?:[|][A-Za-z0-9-]+)*): (.*)$/);
        if (!m) { if (plain === null) plain = l; return; }
        if (fits === null && m[1].split("|").some(function (w) { return w === "-" ? a.length === 0 : a.indexOf(w) >= 0; })) fits = m[2];
    });
    var p = (fits !== null ? fits : plain !== null ? plain : "").split(" · "), say = p[0], stays = p.slice(1).join(" · ");
    if (say === "") return { how: "", line: "", stays: "" };
    if (say === "never" || say === "hand" || say === "nothing") return { how: say, line: "", stays: stays };
    if (say.indexOf("part ") === 0) return { how: "part", line: say.slice(5), stays: stays };
    return { how: "back", line: say, stays: "" };
}

// noted(<what the record kept>, <what stays>): how a change that was made goes back: a takumi line, "hand", "never",
// "nothing", or "" from a time before commands said.
function noted(undo, stays) {
    var u = String(undo || "");
    return u.indexOf("takumi ") === 0 ? (stays ? "part" : "back") : u === "never" || u === "nothing" ? u : "hand";
}

// title(<how>, <tr>): the one way each is said, everywhere. tr puts it in the person's language.
function title(how, tr) {
    return how === "back" ? tr("Can be put back") : how === "part" ? tr("Goes back in part") : how === "never" ? tr("Cannot be taken back")
        : how === "nothing" ? tr("Nothing to put back") : tr("Undo cannot put it back");
}
// sentence(<how>, <stays>, <tr>): the same with what does not come back, what the person does, or what is gone.
function sentence(how, stays, tr) { return title(how, tr) + (stays ? " · " + tr(stays) : ""); }

// brief(<a summary, in the person's language>): what a command does up to its first pause, for a name beside other words.
function brief(text) { return String(text || "").split(/[:;(、，；：（。]|, | — /)[0].trim(); }

if (typeof module !== "undefined") module.exports = { words: words, says: says, noted: noted, title: title, sentence: sentence, brief: brief };
