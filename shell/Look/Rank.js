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
// Whether a row answers a query: every word somewhere in its title, subtitle or keywords (hyphens ignored),
// or the title is a near miss of it.
function matches(r, query) {
    const q = fold(String(query ?? "").trim());
    if (!q) return true;
    const hay = fold((r.title ?? "") + " " + (r.subtitle ?? "") + " " + (r.keywords ?? "")).replace(/-/g, "");
    if (q.replace(/-/g, "").split(/\s+/).filter(w => w).every(w => hay.includes(w))) return true;
    return r.kind !== "Intent" && near(r.title ?? "", q);
}

// Boosts: the query starts the title or a word of it (0.5), is one of the search words (0.5) or starts
// one (0.25 to 0.45, by how much of the word it is: "power" is half of "powerpoint"), or every word of a
// longer query is in the title, hyphens ignored (0.4: "wifi off"), or the title holds it (0.3). A query
// that names a row's kind ("power", "bluetooth", "wifi") lifts that kind's rows by 0.35 more, so the
// word for a subject finds the subject before an app that mentions it.
// Intent's row is the query itself, so it never takes a boost: it stays the fallback.
// history maps a row's id to how often it was picked; each pick adds 0.05.
function rank(list, query, history) {
    const l = fold(String(query ?? "").trim()), ln = l.replace(/-/g, ""), qw = ln.split(/\s+/).filter(w => w);
    const picks = history || {};
    const scored = list.map(r => {
        const t = fold(r.title ?? ""), tn = t.replace(/-/g, ""), words = fold(r.keywords ?? "").split(/\s+/);
        const part = words.reduce((best, w) => w && w.startsWith(l) ? Math.max(best, l.length / w.length) : best, 0);
        const kind = fold(r.kind ?? "").replace(/-/g, "");
        const match = !l || r.kind === "Intent" ? 0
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
    return scored.slice(0, 40);
}

function settingsQuery(query) {
    const q = fold(query).trim();
    return ["settings", "setting", "preferences", "options", "control panel", "system settings", "system preferences"].includes(q);
}

if (typeof module !== "undefined") module.exports = { settingsQuery, fold: fold, rank: rank, near: near, matches: matches };
