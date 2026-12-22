.pragma library
// Takumi's own words in the person's language: the rules shell/Look/Words.qml uses, in plain JavaScript so
// test/words runs the same code under node. lib/words.sh does the same for the commands, with the same
// catalogues (default/words/<code>.json), the same {name} placeholders and the same plural rule.

// The catalogues that fit a locale, best first: "pt_BR.UTF-8" is pt_BR, then pt. English, C and POSIX need
// none: the English sentence is the key.
function codes(locale) {
    const l = String(locale || "").split(".")[0].split("@")[0].replace(/-/g, "_");
    if (l === "" || l === "C" || l === "POSIX" || l === "en" || l.indexOf("en_") === 0) return [];
    const base = l.split("_")[0];
    return base !== l ? [l, base] : [l];
}

// The locale to speak, from the variables gettext reads, in its order: LANGUAGE (its first), LC_ALL,
// LC_MESSAGES, LANG. TAKUMI_LANGUAGE, when set, comes before them all.
function fromEnv(takumi, language, all, messages, lang) {
    if (takumi) return String(takumi);
    const first = String(language || "").split(":")[0];
    return first || all || messages || lang || "";
}

// Whether a number takes a language's "one" form. Japanese and Chinese have only "other"; French and
// Portuguese (Brazil) count everything under two as one: "0 heure", "1,5 heure" (CLDR).
function isOne(code, n) {
    const c = String(code || ""), m = Math.abs(Number(n));
    if (/^(ja|zh)(_|$)/.test(c)) return false;
    if (/^fr(_|$)/.test(c) || c === "pt_BR") return m < 2;
    return m === 1;
}

// Each {name} in the text with args[name]; a placeholder with no value stays as it is.
function fill(text, args) {
    if (!args) return String(text);
    return String(text).replace(/\{([A-Za-z_][A-Za-z0-9_]*)\}/g, (all, k) => args[k] === undefined || args[k] === null ? all : String(args[k]));
}

// A number already in its decimals, with the mark the formats in use put before them: "1.5", "1,5".
function figure(text, point) { return String(text).replace(".", point === "," ? "," : "."); }

// The sentence in the catalogue's language, or the English one.
function tr(catalog, text, args) {
    const t = catalog ? catalog[text] : undefined;
    const said = typeof t === "string" ? t : t && typeof t === "object" ? (t.other || text) : text;
    return fill(said, args);
}

// A sentence with a number: one or other, by the language's rule. The catalogue keeps it under the English
// "other" form. {n} is the number.
function plural(catalog, code, count, one, other, args) {
    const t = catalog ? catalog[other] : undefined;
    let said;
    if (t && typeof t === "object") said = isOne(code, count) ? (t.one || t.other) : t.other;
    else if (typeof t === "string") said = t;
    else said = Math.abs(Number(count)) === 1 ? one : other;
    return fill(said, Object.assign({ n: count }, args || {}));
}
