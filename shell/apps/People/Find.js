.pragma library
// What the People window works out itself, in plain JavaScript so test/people runs the same code under node:
// finding a person by what you type, and the time where they are from this computer's own clock.

// Lower case and without accents: "São" and "sao" read the same, "Łódź" reads "lodz", "Straße" reads "strasse".
function fold(s) {
    return String(s ?? "").normalize("NFD").replace(/[̀-ͯ]/g, "").toLowerCase()
        .replace(/ß/g, "ss").replace(/æ/g, "ae").replace(/œ/g, "oe").replace(/ø/g, "o").replace(/ł/g, "l").replace(/đ/g, "d").replace(/ı/g, "i");
}

// Everything a person can be found by, folded once when the list is read. A number is there as written and as
// digits alone, so "5551234" finds "+1 (555) 123-4567".
function hay(p) {
    const phone = String(p.phone ?? "");
    return fold([p.name, p.role, p.email, phone, phone.replace(/[^0-9+]/g, ""), p.handle, p.city, p.group, p.notes].join("\n"));
}

// True when every word typed is somewhere in the person. Nothing typed finds everyone.
function matches(p, query) {
    const words = fold(query).split(/\s+/).filter(w => w !== "");
    const h = p.hay ?? hay(p);
    return words.every(w => h.includes(w));
}

// The time at a moment (seconds) in a place offset seconds east of UTC: "14:05", or "2:05 PM" on the 12-hour clock.
function timeAt(secs, offset, twelve) {
    const s = ((Math.floor(secs) + offset) % 86400 + 86400) % 86400, h = Math.floor(s / 3600), m = Math.floor(s % 3600 / 60);
    const pad = n => (n < 10 ? "0" : "") + n;
    return twelve ? ((h + 11) % 12 + 1) + ":" + pad(m) + (h < 12 ? "\u00a0AM" : "\u00a0PM") : pad(h) + ":" + pad(m);
}

// How many days ahead the date there is of the date here: 1 when it is already tomorrow there, -1 still yesterday.
function dayShift(secs, offset, here) {
    return Math.floor((Math.floor(secs) + offset) / 86400) - Math.floor((Math.floor(secs) + here) / 86400);
}

// An address that can go after "mailto:" as it is; the same rule as people_address in lib/people.sh.
function address(email) { return /^[^\s@?&%#,;<>"]+@[^\s@?&%#,;<>"]+$/.test(String(email ?? "")); }

// The letters that stand for a person where they have no photo: the first of their first word and of their
// last, "Ana Silva" as "AS", "Émile" as "É". Emoji and marks are not letters ("👩🏽‍💻 Priya" is "P"), nor is what follows
// a name ("Montgomery III", "Reyes, Jr."). Arabic, Hebrew and the scripts of India give one letter: two would join into a word.
function initials(name) {
    const letter = w => {
        for (const c of w) {
            const at = c.codePointAt(0);
            if (at >= 0xD800 && at <= 0xDFFF) continue;                       // half of an emoji's pair
            if (at >= 0x1F000 && at <= 0x1FAFF || at >= 0xFE00 && at <= 0xFE0F || at >= 0x2000 && at <= 0x2BFF) continue;
            if (at < 0x80 ? /[A-Za-z0-9]/.test(c) : at >= 0xC0) return c;
        }
        return "";
    };
    const said = String(name ?? "").trim().split(/\s+/).filter(w => letter(w) !== "");
    const words = said.filter((w, i) => i === 0 || !/^(jr|sr|i{2,3}|iv|vi{0,3}|ix|phd|md)\.?$/i.test(w.replace(/,/g, "")));
    if (words.length === 0) return "";
    const a = letter(words[0]), b = letter(words[words.length - 1]);
    const at = a.charCodeAt(0);
    return words.length === 1 || (at >= 0x0590 && at <= 0x0EFF) ? a.toUpperCase() : a.toUpperCase() + b.toUpperCase();
}

// A picture's file as an address an Image can load: each part of the path escaped, and after "?v=" a word that
// changes when the file does, so a photo that was replaced is read again rather than taken from memory.
function fileUrl(path, at) {
    if (!path) return "";
    return "file://" + String(path).split("/").map(encodeURIComponent).join("/") + (at ? "?v=" + encodeURIComponent(at) : "");
}
