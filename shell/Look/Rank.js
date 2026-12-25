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
    s = String(s ?? "");
    let text = "", before = " ";
    const at = {}, from = [];
    if (/^[\x00-\x7f·]*$/.test(s)) {   // plain letters, as nearly every row is: no accents to take off, a tenth of the time
        let was = false, lower = false;   // the character before: a letter or a digit; a small letter
        for (let i = 0; i < s.length; i++) {
            const c = s.charCodeAt(i);
            if (c === 45) { was = false; lower = false; continue; }
            const up = c >= 65 && c <= 90, low = c >= 97 && c <= 122, word = up || low || (c >= 48 && c <= 57);
            if (word && (!was || (up && lower))) at[from.length] = true;
            from.push(i); was = word; lower = low;
        }
        return { text: s.toLowerCase().replace(/-/g, ""), at: at, from: from };
    }
    const letters = Array.from(s);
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
// What a row says, read once and kept for as long as the row lives: a letter typed is asked of some 330 rows, and
// reading them again each time held the shell up for a tenth of a second. A row whose words changed is read again.
// Kept on the row itself, unseen by copies and JSON: Qt 6.12's WeakMap brings the whole shell down once the memory of
// a gone row is taken back.
function learn(r) {
    const k = r.known_;
    if (k && k.title === r.title && k.subtitle === r.subtitle && k.keywords === r.keywords) return k;
    const kw = r.keywords ?? "", t = fold(r.title ?? "");
    const now = { title: r.title, subtitle: r.subtitle, keywords: r.keywords, name: read(r.title),
                  all: read((r.title ?? "") + " \u00b7 " + (r.subtitle ?? "") + " \u00b7 " + kw),
                  said: read((r.title ?? "") + " \u00b7 " + " \u00b7 " + kw),
                  fold: t, plain: t.replace(/-/g, ""), words: fold(kw).split(/\s+/).filter(w => w) };
    if (Object.isExtensible(r)) Object.defineProperty(r, "known_", { value: now, configurable: true, writable: true });
    return now;
}
function typed(query) { return fold(String(query ?? "").trim()).replace(/-/g, "").split(/\s+/).filter(w => w); }

// How a row holds a query's words: 2 when each begins a word of it, or is long enough (five letters) to mean itself
// inside one ("bildschirm" in Sperrbildschirm); 1 when a short one is only a scrap of another word ("ter" in Printer);
// 0 when one is not there. One or two letters begin half the words there are, so they mean a name's beginning: found
// only in what the row says about itself ("fi" in "a finger"), they are a scrap.
function held(r, query) {
    const known = learn(r), t = known.all, name = known.name;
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

// Small words that say how a thing is asked for, not what it is. With them "make text bigger", "set an alarm" and
// "empty the trash" found nothing, though each is there. subject() is what is left without them, "" when that is the
// query itself or nothing; it is looked for only when the whole of what was typed finds nothing (answers()).
const small = "a an the my this that to i we me please how do can could you want need would like make set turn open change go put get show give let up down".split(" ");
function subject(query) {
    const all = fold(String(query ?? "").trim()).split(/\s+/), rest = all.filter(w => !small.includes(w));
    return rest.length && rest.length < all.length ? rest.join(" ") : "";
}
// The words a list of rows is searched by: what was typed, or its subject when no row holds all of what was typed.
function answers(list, query) {
    const less = subject(query);
    return less && !list.some(r => r.kind !== "Intent" && held(r, query) > 0) ? less : query;
}
// A sentence meant for the assistant, not a search: a question, or four words and more. Its row then stands first,
// unless a row holds every word that was typed; below that it stands last, so it can always be asked.
const asks = "why what who when where which how is are am was were does did should will explain tell help write find summarise summarize warum was wer wann wo wie welche pourquoi quoi qui quand comment por que quien cuando donde como quem quando onde kwa nini nani lini wapi vipi".split(" ");
function sentence(query) {
    const all = fold(String(query ?? "").trim()).split(/\s+/).filter(w => w);
    return all.length >= 4 || (all.length > 1 && (/[?？]$/.test(String(query).trim()) || (all.length > 2 && asks.includes(all[0]))));
}

// Boosts: the query is the whole title (0.9), or the whole name of the app a row gets (its named, 0.9: asked for
// "chatgpt", getting ChatGPT comes before another app that is found by the word; one you have is still first), is a
// word of it (0.55), starts it or a word of it (0.5), is one of the search words or some of them in a row (0.35: "turn off"), or starts one (0.15 to 0.3,
// by how much of the word it is: "power" is half of "powerpoint"), or every word of a longer query is in the title,
// hyphens ignored (0.4: "wifi off"), or the title holds it (0.3). So a thing called what you typed comes before one
// that only answers to it. A query that names a row's kind ("power", "bluetooth", "wifi") lifts that kind's rows by
// 0.35 more, so the word for a subject finds the subject before an app that mentions it.
// Rows of the same score keep the order they came in: Qt's sort does not promise that, so it is asked for.
// Intent's row is the query itself, so it never takes a boost: it stays the fallback (sentence() says when it leads).
// Once a row holds the query properly (held: 2), those with only a scrap of it go: "ter" is Terminal, not a Printer too.
// A row its provider found for a reason of its own holds none of the words, and stays. Once a name answers the query,
// three rows that only mention it in the line under theirs are enough: "files" is Files, not every app that opens some.
// history maps a row's id to how often it was picked; each pick adds 0.05.
function rank(list, query, history) {
    const asked = query;
    query = answers(list, query);
    const l = fold(String(query ?? "").trim()), ln = l.replace(/-/g, ""), qw = ln.split(/\s+/).filter(w => w);
    const picks = history || {};
    let rows = list.map((r, i) => ({ row: r, at: i, holds: !l || r.kind === "Intent" ? 0 : held(r, query) }));
    if (rows.some(x => x.holds === 2)) rows = rows.filter(x => x.holds !== 1);
    for (const x of rows) {
        const r = x.row, known = learn(r), t = known.fold, tn = known.plain;
        const part = !l ? 0 : known.words.reduce((best, w) => w.startsWith(l) ? Math.max(best, l.length / w.length) : best, 0);
        const kind = fold(r.kind ?? "").replace(/-/g, ""), own = !l ? [] : t.split(/[\s·]+/);
        const best = !l || r.kind === "Intent" ? 0
                    : r.named && fold(r.named).replace(/-/g, "") === ln ? 0.9
                    : tn === ln ? 0.9
                    : own.includes(l) ? 0.55
                    : (t.startsWith(l) || own.some(w => w.startsWith(l))) ? 0.5
                    : qw.length > 1 && qw.every(w => tn.includes(w)) ? 0.4
                    : part === 1 || (qw.length > 1 && (" " + known.words.join(" ") + " ").includes(" " + l + " ")) ? 0.35
                    : t.includes(l) ? 0.3
                    : part > 0 ? 0.15 + 0.15 * part
                    : near(r.title, l) ? 0.2 : 0;
        const match = kind === "emoji" ? Math.min(best, 0.3) : best;   // "camera" is the camera, not a picture of one
        const boost = match + (ln.length >= 2 && r.kind !== "Intent" && (kind === ln || kind + "s" === ln) ? 0.35 : 0);
        x.match = match;
        // A steady row keeps its provider's order: the network you are on stays first, however often
        // you picked another.
        x.score = r.score + boost + (r.steady ? 0 : (picks[r.id] ?? 0) * 0.05);
    }
    // Scores are sums of tenths: what differs by less than a millionth is the same.
    rows.sort((a, b) => Math.abs(b.score - a.score) > 1e-6 ? b.score - a.score : (b.match - a.match) || (a.at - b.at));
    let mentions = 3;
    if (l && rows.some(x => x.row.kind !== "Intent" && held({ title: x.row.title }, query) === 2))
        rows = rows.filter(x => {
            if (x.row.kind === "Intent" || x.holds === 0) return true;
            const known = learn(x.row);
            return typed(query).every(w => known.said.text.includes(w)) || mentions-- > 0;
        });
    const own = rows.find(x => x.row.kind === "Intent" && String(x.row.id).startsWith("intent:"));
    if (own && rows.length > 1) {
        rows = rows.filter(x => x !== own).slice(0, 39);
        const first = sentence(asked) && !rows.some(x => x.holds === 2 && query === asked);
        // Hands is told first of all while it is on.
        if (first) rows.splice(rows.findIndex(x => x.row.kind !== "Hands") < 0 ? rows.length : rows.findIndex(x => x.row.kind !== "Hands"), 0, own);
        else rows.push(own);
    }
    return rows.slice(0, 40).map(x => Object.assign({}, x.row, { score: x.score }));
}

function settingsQuery(query) {
    const q = subject(query) || fold(query).trim();   // "open settings" and "change my settings" too
    return ["settings", "setting", "preferences", "options", "control panel", "system settings", "system preferences"].includes(q);
}

if (typeof module !== "undefined") module.exports = { settingsQuery, fold: fold, rank: rank, near: near, matches: matches, held: held, answers: answers, subject: subject, sentence: sentence, learn: learn, read: read, stands: stands, typed: typed };
