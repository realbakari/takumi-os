// Folio scripture helpers.
// Plain JavaScript shared by the QML views and usable from Node for testing:
//   var Bible = require("./Bible.js");
// Positions are 0-based internally; references shown to readers are 1-based.

var ALIASES = {
    "gn": "genesis", "lv": "leviticus", "nm": "numbers", "dt": "deuteronomy",
    "jsh": "joshua", "jg": "judges", "jdg": "judges", "jdgs": "judges", "rth": "ruth",
    "1sm": "1samuel", "2sm": "2samuel", "1kgs": "1kings", "2kgs": "2kings",
    "jb": "job", "pss": "psalms", "prv": "proverbs", "qoh": "ecclesiastes",
    "sos": "song", "sg": "song", "songofsongs": "song", "canticles": "song",
    "ezk": "ezekiel", "dn": "daniel", "jl": "joel",
    "mt": "matthew", "mk": "mark", "mrk": "mark", "lk": "luke", "jn": "john", "jhn": "john",
    "rm": "romans", "php": "philippians", "1th": "1thessalonians", "2th": "2thessalonians",
    "1tm": "1timothy", "2tm": "2timothy", "phm": "philemon", "hb": "hebrews",
    "jas": "james", "jm": "james", "1pt": "1peter", "2pt": "2peter",
    "1jn": "1john", "2jn": "2john", "3jn": "3john", "jd": "jude",
    "rv": "revelation", "apocalypse": "revelation"
};

var REFERENCE = /^\s*((?:[1-3]\s*)?[a-z][a-z.'\s]*?)\s*(?:(\d+)(?:\s*[:.]\s*(\d+)(?:\s*[-–—]\s*(\d+))?)?)?\s*$/i;

function toInt(value) {
    var n = parseInt(value, 10);
    return isNaN(n) ? 0 : n;
}

function normalizeKey(name) {
    var t = String(name === undefined || name === null ? "" : name).toLowerCase();
    t = t.replace(/\./g, " ").replace(/\s+/g, " ").trim();
    t = t.replace(/^(iii|3rd|third)\s+/, "3");
    t = t.replace(/^(ii|2nd|second)\s+/, "2");
    t = t.replace(/^(i|1st|first)\s+/, "1");
    return t.replace(/[^a-z0-9]/g, "");
}

function normalizeText(text) {
    return String(text === undefined || text === null ? "" : text)
        .toLowerCase()
        .replace(/[’']/g, "")
        .replace(/[^a-z0-9]+/g, " ")
        .trim();
}

function bookKeys(books) {
    var keys = [];
    for (var i = 0; i < books.length; i++)
        keys.push(normalizeKey(books[i].name));
    return keys;
}

function findBook(name, books, minPrefix) {
    var key = normalizeKey(name);
    if (!key || !books || !books.length)
        return -1;
    var keys = bookKeys(books);
    var i;
    for (i = 0; i < keys.length; i++)
        if (keys[i] === key)
            return i;
    if (Object.prototype.hasOwnProperty.call(ALIASES, key)) {
        var target = ALIASES[key];
        for (i = 0; i < keys.length; i++)
            if (keys[i] === target)
                return i;
        for (i = 0; i < keys.length; i++)
            if (keys[i].indexOf(target) === 0)
                return i;
    }
    if (minPrefix > 0 && key.length >= minPrefix) {
        for (i = 0; i < keys.length; i++)
            if (keys[i].indexOf(key) === 0)
                return i;
    }
    return -1;
}

function parseReference(query, books) {
    var m = REFERENCE.exec(String(query === undefined || query === null ? "" : query));
    if (!m)
        return null;
    var explicit = !!m[2];
    var b = findBook(m[1], books, explicit ? 2 : 3);
    if (b < 0)
        return null;
    return {
        book: b,
        chapter: explicit ? toInt(m[2]) : 0,
        verse: m[3] ? toInt(m[3]) : 0,
        verseEnd: m[4] ? toInt(m[4]) : 0,
        explicit: explicit,
        hasVerse: !!m[3], hasEnd: !!m[4]
    };
}

function formatReference(books, b, c, v) {
    var name = books[b] ? String(books[b].name) : "";
    var label = name + " " + (c + 1);
    if (v !== undefined && v !== null && v >= 0)
        label += ":" + (v + 1);
    return label;
}

function plural(count, word) {
    return count + " " + word + (count === 1 ? "" : "s");
}

function resolveReference(ref, books) {
    var book = books[ref.book];
    var name = String(book.name);
    var count = book.chapters.length;
    var ch = ref.explicit ? ref.chapter : 1;
    var verse = ref.verse;
    var verseEnd = ref.verseEnd;
    if ((ref.hasVerse && verse < 1) || (ref.hasEnd && verseEnd < verse))
        return { ok: false, message: "Use verse numbers starting at 1 and a range in ascending order." };
    if (count === 1 && ref.explicit && verse === 0 && ch > 1) {
        verse = ch;
        ch = 1;
    }
    if (ch < 1 || ch > count)
        return { ok: false, message: name + " has " + plural(count, "chapter") + "." };
    var verses = book.chapters[ch - 1] || [];
    if (verse > 0) {
        if (verse > verses.length || verseEnd > verses.length)
            return { ok: false, message: name + " " + ch + " has " + plural(verses.length, "verse") + "." };
        var end = verseEnd || verse;
        var results = [];
        for (var v = verse; v <= end; v++) {
            results.push({
                book: ref.book, chapter: ch - 1, verse: v - 1,
                label: formatReference(books, ref.book, ch - 1, v - 1),
                text: String(verses[v - 1]), whole: false
            });
        }
        return { ok: true, results: results, jump: { book: ref.book, chapter: ch - 1, verse: verse - 1, highlight: true } };
    }
    return {
        ok: true,
        results: [{
            book: ref.book, chapter: ch - 1, verse: 0,
            label: name + " " + ch,
            text: verses.length ? String(verses[0]) : "",
            whole: true
        }],
        jump: { book: ref.book, chapter: ch - 1, verse: 0, highlight: false }
    };
}

function validateBooks(data) {
    if (!Array.isArray(data) || data.length === 0)
        return "bible.json does not contain a list of books.";
    for (var i = 0; i < data.length; i++) {
        var b = data[i];
        if (!b || typeof b.name !== "string" || !b.name.trim() || !Array.isArray(b.chapters) || !b.chapters.length)
            return "Book " + (i + 1) + " in bible.json is malformed.";
        for (var c = 0; c < b.chapters.length; c++) {
            var lines = b.chapters[c];
            if (!Array.isArray(lines) || !lines.length || lines.some(function (line) {
                return typeof line !== "string" || !line.trim();
            }))
                return b.name + " " + (c + 1) + " in bible.json is malformed.";
        }
    }
    return "";
}

function buildIndex(books) {
    var index = { text: [], book: [], chapter: [], verse: [] };
    for (var b = 0; b < books.length; b++) {
        var chapters = books[b].chapters;
        for (var c = 0; c < chapters.length; c++) {
            var verses = chapters[c];
            for (var v = 0; v < verses.length; v++) {
                index.text.push(" " + normalizeText(verses[v]) + " ");
                index.book.push(b);
                index.chapter.push(c);
                index.verse.push(v);
            }
        }
    }
    return index;
}

function keyFor(book, chapter, verse) {
    return [book, chapter, verse].join(":");
}

function savedPlaces(raw, books) {
    var keys;
    try { keys = JSON.parse(raw); } catch (err) { return []; }
    if (!Array.isArray(keys)) return [];
    var seen = {};
    return keys.filter(function (key) {
        if (typeof key !== "string" || !/^\d+:\d+:\d+$/.test(key) || seen[key])
            return false;
        var p = key.split(":").map(Number);
        if (!books[p[0]] || !books[p[0]].chapters[p[1]] || p[2] >= books[p[0]].chapters[p[1]].length)
            return false;
        seen[key] = true;
        return keyFor(p[0], p[1], p[2]) === key;
    });
}

function clampPlace(books, b, c, v) {
    if (!books || !books.length)
        return { book: 0, chapter: 0, verse: 0 };
    var book = Math.max(0, Math.min(books.length - 1, toInt(b)));
    var chapters = books[book].chapters;
    var chapter = Math.max(0, Math.min(Math.max(0, chapters.length - 1), toInt(c)));
    var verses = chapters[chapter] || [];
    var verse = Math.max(0, Math.min(Math.max(0, verses.length - 1), toInt(v)));
    return { book: book, chapter: chapter, verse: verse };
}

function neighborChapter(books, b, c, step) {
    if (!books || !books.length)
        return null;
    c += step;
    while (b >= 0 && b < books.length) {
        if (c >= 0 && c < books[b].chapters.length)
            return { book: b, chapter: c };
        if (step > 0) {
            b += 1;
            c = 0;
        } else {
            b -= 1;
            if (b >= 0)
                c = books[b].chapters.length - 1;
        }
    }
    return null;
}

function scanPhrase(index, needle, limit) {
    var hits = [];
    var total = 0;
    var t = index.text;
    for (var i = 0; i < t.length; i++) {
        if (t[i].indexOf(needle) !== -1) {
            total++;
            if (hits.length < limit)
                hits.push(i);
        }
    }
    return { hits: hits, total: total };
}

function scanWords(index, words, limit) {
    var hits = [];
    var total = 0;
    var t = index.text;
    for (var i = 0; i < t.length; i++) {
        var all = true;
        for (var w = 0; w < words.length; w++) {
            if (t[i].indexOf(words[w]) === -1) {
                all = false;
                break;
            }
        }
        if (all) {
            total++;
            if (hits.length < limit)
                hits.push(i);
        }
    }
    return { hits: hits, total: total };
}

function emptyOutcome(query) {
    return { kind: "empty", query: query || "", results: [], total: 0, lead: 0, message: "", jump: null };
}

function search(books, index, query, limit) {
    var q = String(query === undefined || query === null ? "" : query).replace(/\s+/g, " ").trim();
    var out = emptyOutcome(q);
    if (!q || !books || !books.length)
        return out;
    var max = limit > 0 ? limit : 400;
    var lead = [];
    var ref = parseReference(q, books);
    if (ref) {
        var resolved = resolveReference(ref, books);
        if (ref.explicit) {
            if (resolved.ok) {
                out.kind = "reference";
                out.results = resolved.results;
                out.total = resolved.results.length;
                out.lead = resolved.results.length;
                out.jump = resolved.jump;
            } else {
                out.kind = "invalid";
                out.message = resolved.message;
            }
            return out;
        }
        if (resolved.ok)
            lead = resolved.results;
    }
    var needle = normalizeText(q);
    if (needle.length < 2 || !index) {
        out.kind = lead.length ? "reference" : "short";
        out.results = lead;
        out.total = lead.length;
        out.lead = lead.length;
        out.message = lead.length ? "" : "Type at least two letters.";
        return out;
    }
    var found = scanPhrase(index, needle, max);
    out.kind = "phrase";
    if (found.total === 0) {
        var words = needle.split(" ").filter(function (w) { return w.length > 0; });
        if (words.length > 1) {
            var loose = scanWords(index, words, max);
            if (loose.total > 0) {
                found = loose;
                out.kind = "words";
            }
        }
    }
    var hits = [];
    for (var i = 0; i < found.hits.length; i++) {
        var k = found.hits[i];
        var b = index.book[k], c = index.chapter[k], v = index.verse[k];
        hits.push({
            book: b, chapter: c, verse: v,
            label: formatReference(books, b, c, v),
            text: String(books[b].chapters[c][v]),
            whole: false
        });
    }
    out.results = lead.concat(hits);
    out.total = found.total;
    out.lead = lead.length;
    if (out.results.length === 0) {
        out.kind = "none";
        out.message = "No verses contain “" + q + "”.";
    }
    return out;
}

if (typeof module !== "undefined" && module.exports) {
    module.exports = {
        normalizeKey: normalizeKey,
        normalizeText: normalizeText,
        findBook: findBook,
        parseReference: parseReference,
        resolveReference: resolveReference,
        formatReference: formatReference,
        validateBooks: validateBooks,
        buildIndex: buildIndex,
        keyFor: keyFor,
        savedPlaces: savedPlaces,
        clampPlace: clampPlace,
        neighborChapter: neighborChapter,
        emptyOutcome: emptyOutcome,
        search: search
    };
}
