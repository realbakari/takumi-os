.pragma library
// How the Palette orders its rows (shell/Core/Providers.qml calls rank()). Plain JavaScript, so
// test/logic.js runs the same code under node. See docs/palette.md.

// Lower case without accents: "Café" finds "cafe".
function fold(s) { return String(s ?? "").normalize("NFD").replace(/[̀-ͯ]/g, "").toLowerCase(); }

// A near miss of a title, for a query that matches nothing by its letters: its words' initials ("vsc" is
// Visual Studio Code, from three letters, or two for a two-word title), or one slip after the first letter of
// a word of five letters or more, or of the start of one: a letter missing, extra, wrong or two swapped
// ("firfox", "thunderbrid"). Only titles count, so a near miss never reaches into keywords, and it ranks
// under every true match (0.2).
function words(t) { return fold(t).split(/[\s\-.·_]+/).filter(w => w); }
function initials(t) { return words(t).map(w => w[0]).join(""); }
function oneSlip(a, b) {
    if (a === b) return true;
    const la = a.length, lb = b.length;
    if (Math.abs(la - lb) > 1) return false;
    let i = 0;
    while (i < la && i < lb && a[i] === b[i]) i++;
    if (la === lb) {
        if (a.slice(i + 1) === b.slice(i + 1)) return true;                     // one letter wrong
        return a[i] === b[i + 1] && a[i + 1] === b[i] && a.slice(i + 2) === b.slice(i + 2);   // two swapped
    }
    return la > lb ? a.slice(i + 1) === b.slice(i) : a.slice(i) === b.slice(i + 1);   // one extra or missing
}
function near(title, query) {
    const q = fold(String(query ?? "").trim());
    if (q.length < 2 || /\s/.test(q)) return false;
    const ws = words(title), ini = initials(title);
    if (ws.length >= 2 && q.length >= Math.min(3, ws.length) && ini.startsWith(q)) return true;
    if (q.length < 5) return false;
    // The word, or its start while it is still being typed ("thundrb" is on its way to Thunderbird).
    // The first letter must be right: "power" never finds Tower, a slip is a letter later in the word.
    return ws.some(w => w.length >= 5 && w[0] === q[0] && [0, 1, -1].some(d => q.length + d <= w.length && oneSlip(w.slice(0, q.length + d), q)));
}
// ---- Where a typed word stands in a row's words

// The text as a search reads it (folded, hyphens left out: "wifi" is Wi-Fi) and every place in it where a word
// begins: after a space or a mark, and at a capital inside a word ("office" finds LibreOffice). Letters outside the
// Latin, Greek and Cyrillic alphabets begin one each: Chinese, Japanese and Thai put no space between words, and
// Arabic and Hebrew join their small words to the next. from says which letter of the text each one read is.
function read(s) {
    let text = "", before = " ";
    const at = {}, from = [], letters = Array.from(String(s ?? ""));
    letters.forEach((letter, i) => { for (const c of letter.normalize("NFD")) {
        if (c >= "\u0300" && c <= "\u036f") continue;
        if (c === "-") { before = c; continue; }
        const low = c.toLowerCase(), up = c.toUpperCase();
        const word = low !== up || (c >= "0" && c <= "9") || c >= "\u0590";
        const was = before.toLowerCase() !== before.toUpperCase() || (before >= "0" && before <= "9") || before >= "\u0590";
        if (word && (!was || c >= "\u0590" || (c === up && low !== up && before === before.toLowerCase() && before !== before.toUpperCase()))) at[text.length] = true;
        for (let k = 0; k < low.length; k++) from.push(i);
        text += low; before = c;
    } });
    return { text: text, at: at, from: from };
}
// Where <word> stands in a read text: at the start of a word if it does anywhere, else wherever it is; -1 when it
// is not there.
function stands(t, word) {
    for (let i = t.text.indexOf(word); i >= 0; i = t.text.indexOf(word, i + 1)) if (t.at[i]) return i;
    return t.text.indexOf(word);
}
function typed(query) { return fold(String(query ?? "").trim()).replace(/-/g, "").split(/\s+/).filter(w => w); }

// How a row holds a query's words: 2 when each begins a word of it, or is long enough (five letters) to mean itself
// inside one ("bildschirm" in Sperrbildschirm); 1 when a short one is only a scrap of another word ("ter" in Printer);
// 0 when one is not there. One or two letters begin half the words there are, so they mean a name's beginning: found
// only in what the row says about itself ("fi" in "a finger"), they are a scrap.
function held(r, query) {
    const t = read((r.title ?? "") + " \u00b7 " + (r.subtitle ?? "") + " \u00b7 " + (r.keywords ?? "")), name = read(r.title);
    return typed(query).reduce((least, w) => {
        const brief = w.length < 3 && w[0] < "\u0590", i = stands(brief ? name : t, w);
        const well = i >= 0 && ((brief ? name : t).at[i] || w.length >= 5);
        return Math.min(least, well ? 2 : t.text.includes(w) ? 1 : 0);
    }, 2);
}
// Whether a row answers a query: every word somewhere in its title, subtitle or keywords, or the title is a near miss
// of it. rank() lets a scrap of a word answer only when nothing better does.
function matches(r, query) {
    if (!fold(String(query ?? "").trim())) return true;
    return held(r, query) > 0 || (r.kind !== "Intent" && near(r.title ?? "", query));
}

// Boosts: the query is the whole title (0.6), or the whole name of the app a row gets (its named, 0.9: asked for
// "chatgpt", getting ChatGPT comes before another app that is found by the word; one you have is still first), starts it or a word of it (0.5), is one of the search words (0.5) or
// starts one (0.25 to 0.45, by how much of the word it is: "power" is half of "powerpoint"), or every word of a
// longer query is in the title, hyphens ignored (0.4: "wifi off"), or the title holds it (0.3). A query
// that names a row's kind ("power", "bluetooth", "wifi") lifts that kind's rows by 0.35 more, so the
// word for a subject finds the subject before an app that mentions it.
// Intent's row is the query itself, so it never takes a boost: it stays the fallback.
// Once a row holds the query properly (held: 2), those with only a scrap of it go: "ter" is Terminal, not a Printer too.
// A row its provider found for a reason of its own holds none of the words, and stays. Once a name answers the query,
// three rows that only mention it in the line under theirs are enough: "files" is Files, not every app that opens some.
// history maps a row's id to how often it was picked; each pick adds 0.05.
function rank(list, query, history) {
    const l = fold(String(query ?? "").trim()), ln = l.replace(/-/g, ""), qw = ln.split(/\s+/).filter(w => w);
    const picks = history || {};
    const holds = l ? list.map(r => r.kind === "Intent" ? 0 : held(r, query)) : [];
    if (holds.includes(2)) list = list.filter((r, i) => holds[i] !== 1);
    const scored = list.map(r => {
        const t = fold(r.title ?? ""), tn = t.replace(/-/g, ""), words = fold(r.keywords ?? "").split(/\s+/);
        const part = words.reduce((best, w) => w && w.startsWith(l) ? Math.max(best, l.length / w.length) : best, 0);
        const kind = fold(r.kind ?? "").replace(/-/g, "");
        const match = !l || r.kind === "Intent" ? 0
                    : r.named && fold(r.named).replace(/-/g, "") === ln ? 0.9
                    : tn === ln ? 0.6
                    : (t.startsWith(l) || t.split(/[\s·]+/).some(w => w.startsWith(l))) ? 0.5
                    : part === 1 ? 0.5
                    : part > 0 ? 0.25 + 0.2 * part
                    : qw.length > 1 && qw.every(w => tn.includes(w)) ? 0.4
                    : t.includes(l) ? 0.3
                    : near(r.title, l) ? 0.2 : 0;
        const boost = match + (ln.length >= 2 && r.kind !== "Intent" && (kind === ln || kind + "s" === ln) ? 0.35 : 0);
        // A steady row keeps its provider's order: the network you are on stays first, however often
        // you picked another.
        return Object.assign({}, r, { score: r.score + boost + (r.steady ? 0 : (picks[r.id] ?? 0) * 0.05) });
    });
    scored.sort((a, b) => b.score - a.score);
    if (!l || !scored.some(r => r.kind !== "Intent" && held({ title: r.title }, query) === 2)) return scored.slice(0, 40);
    let mentions = 3;
    return scored.filter(r => r.kind === "Intent" || held({ title: r.title, keywords: r.keywords }, query) > 0 || held(r, query) === 0
                              || mentions-- > 0).slice(0, 40);
}

function settingsQuery(query) {
    const q = fold(query).trim();
    return ["settings", "setting", "preferences", "options", "control panel", "system settings", "system preferences"].includes(q);
}

if (typeof module !== "undefined") module.exports = { settingsQuery, fold: fold, rank: rank, near: near, matches: matches, held: held, read: read, stands: stands, typed: typed };
