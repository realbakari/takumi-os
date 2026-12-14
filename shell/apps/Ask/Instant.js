.pragma library
// Ask's instant command: while the person types, the one Takumi command their words already name, found here, on
// this computer, without the assistant. "night light" is `takumi switch nightlight`; "glass off" is `takumi
// switch glass off`. Only a command that changes nothing it cannot put back without asking (risk 0) is offered,
// and only one that needs nothing more than a choice its usage lists ([on|off]); anything longer, or any word
// left over, is the assistant's to read. Plain JavaScript, checked by test/routines under node. See docs/intent.md.

// Lower case without accents.
function fold(s) { return String(s === undefined || s === null ? "" : s).normalize("NFD").replace(/[̀-ͯ]/g, "").toLowerCase(); }

// Words that only say "do it": they never decide which command.
var filler = ["turn", "switch", "put", "set", "make", "the", "a", "my", "please", "show", "open", "me", "to", "now", "takumi"];
var groupsNot = ["intent", "mcp", "ask", "routine", "model"];

// The choices a usage offers ([] when it takes none it must have), or null when it needs more than a choice. Flags
// ([--json], [-y | --bootstrap]) and optional words it can do without ([place]) are left out: it runs without them.
function choicesOf(usage) {
    var u = String(usage || "");
    if (/<[^>]*>/.test(u.replace(/\[[^\]]*\]/g, ""))) return null;
    var groups = u.match(/\[[^\]]*\]/g) || [];
    if (u.replace(/\[[^\]]*\]/g, "").trim() !== "") return null;
    for (var i = 0; i < groups.length; i++) {
        var g = groups[i].slice(1, -1).replace(/\.\.\.|…/g, "").trim();
        if (/^[\w-]+(\|[\w-]+)+$/.test(g) && g.charAt(0) !== "-") return g.split("|");
    }
    return [];
}
var little = ["from", "the", "and", "for", "with", "at", "of", "an", "to", "on", "off", "or", "your", "its", "this"];
// manifest: takumi --manifest, as it is. Returns {argv, line, title, summary, choices, chosen} or null.
function match(manifest, text) {
    var raw = fold(text).replace(/[.!?]+$/, "").trim();
    if (raw === "" || raw.length > 48 || /[,;:"'?]/.test(raw)) return null;
    var words = raw.split(/\s+/).filter(function (w) { return filler.indexOf(w) < 0; });
    if (words.length === 0 || words.length > 4) return null;
    var best = null, tie = false;
    for (var i = 0; i < manifest.length; i++) {
        var c = manifest[i];
        if ((c.risk || 0) !== 0 || groupsNot.indexOf(c.group) >= 0) continue;
        var choices = choicesOf(c.usage);
        if (choices === null) continue;
        var chosen = "", rest = [];
        for (var j = 0; j < words.length; j++) {
            if (!chosen && choices.indexOf(words[j]) >= 0) chosen = words[j];
            else rest.push(words[j]);
        }
        // Only a choice ("battery"): it names that command if no other offers the same word.
        if (rest.length === 0) {
            if (!chosen) continue;
            if (!best || 2 > best.score) { best = { score: 2, c: c, choices: choices, chosen: chosen }; tie = false; }
            else if (best.score === 2) tie = true;
            continue;
        }
        var title = fold(c.title || "").replace(/-/g, "");
        var titleWords = title.split(/[\s·]+/);
        var hay = (title + " " + c.group + " " + c.name + " " + fold((c.keywords || []).join ? (c.keywords || []).join(" ") : c.keywords)).split(/[\s·]+/);
        var joined = rest.join(" ").replace(/-/g, "");
        // Every word must start a word of its title, group, name or search words; the title said whole is best.
        var all = rest.every(function (w) { return hay.some(function (h) { return h.length >= 2 && h.indexOf(w.replace(/-/g, "")) === 0; }); });
        var merged = rest.join("").replace(/-/g, "");
        // Said as its name: its group's own command first ("health"), then a command by its name ("drive health"
        // is also "health"), or group and name run together ("screenshot").
        var asGroup = c.name === "main" && c.group === merged;
        var asName = asGroup || c.name === merged || c.group + c.name === merged;
        if (!all && !asName) continue;
        // Said in part, it must be at least half of what the title says ("glass" for Glass windows), never one word
        // of a long one ("files" is not Restore files from a backup).
        var weighty = titleWords.filter(function (t) { return t.length >= 3 && little.indexOf(t) < 0; }).length;
        var inTitle = rest.every(function (w) { return titleWords.some(function (t) { return t.indexOf(w) === 0; }); });
        var score = asGroup ? 3.25 : title === joined || asName ? 3 : inTitle && rest.length * 2 >= weighty ? 2 : 1;
        // A word that is a whole word of it outranks one that only starts one.
        var whole = rest.filter(function (w) { return hay.indexOf(w) >= 0; }).length / rest.length;
        score += whole * 0.5;
        if (!best || score > best.score) { best = { score: score, c: c, choices: choices, chosen: chosen }; tie = false; }
        else if (score === best.score) tie = true;
    }
    if (!best || tie || best.score < 2) return null;
    var argv = ["takumi", best.c.group];
    if (best.c.name !== "main") argv.push(best.c.name);
    return {
        argv: argv,
        line: argv.join(" "),
        title: best.c.title || String(best.c.summary || "").split(/[:;,]| or | from /)[0].replace(/\.$/, ""),
        summary: String(best.c.summary || "").replace(/\.$/, ""),
        choices: best.choices,
        chosen: best.chosen
    };
}

if (typeof module !== "undefined") module.exports = { match: match, choicesOf: choicesOf };
