.pragma library
// Qt's C locale reports narrow weekday names as 1…7. Keep those separate from day numbers.
function weekdayInitial(narrow, shortName) {
    return !narrow || /^[0-9]+$/.test(narrow) ? Array.from(shortName)[0] || narrow : narrow;
}
// The weekday, day and month as a language writes them, for the clocks drawn on the sky (Daylight, the
// screensaver): the locale's long date with its year taken out, so "Tuesday 15 December" in English (UK),
// "Tuesday, December 15" in English (US), "Dienstag, 15. Dezember" in German, "12月15日火曜日" in Japanese.
// Given the locale's long date format (Qt.locale().dateFormat(Locale.LongFormat)). A format left without a day or
// a month falls back to the English (UK) order.
function dayMonth(longFormat) {
    const f = String(longFormat ?? "")
        .replace(/(\s*'[^']*')?[,.\s\/-]*y+[年년]?(\s*'[^']*')?[,.]?/g, " ")
        .replace(/\s+/g, " ").replace(/^[\s,.\/-]+|[\s,\/-]+$/g, "");
    return f.indexOf("d") >= 0 && f.indexOf("M") >= 0 ? f : "dddd d MMMM";
}
// A date the shell asks for in the English order ("ddd d MMM", "d MMMM yyyy", with a time after it or not), in the
// order and with the marks of the language: "Di 22. Dez", "22 de diciembre de 2026", "12月22日(火)". English has two
// orders, and the locale's own long date (longFormat) says which: "Tue, Dec 22" where the month comes first.
// A month with its year and no day ("MMMM yyyy") the same way: "Dezember 2026", "diciembre de 2026", "2026年12月".
function inOrder(form, language, longFormat) {
    const lang = String(language || "").slice(0, 2).toLowerCase(), monthFirst = lang === "en" && monthLeads(longFormat);
    if (/^M{3,4} yyyy$/.test(form)) return yearLeads(lang) ? "yyyy年M月" : (lang === "es" || lang === "pt") && form.length > 8 ? "MMMM 'de' yyyy" : form;
    return String(form).replace(/(d{3,4} )?\bd (M{3,4})( yyyy)?/, (all, week, month, year) => {
        const w = (week || "").trim();
        if (monthFirst) return (w ? w + ", " : "") + month + " d" + (year ? "," + year : "");
        if (lang === "de") return (w ? w + (w.length > 3 ? ", " : " ") : "") + "d. " + month + (year || "");
        if (lang === "es" || lang === "pt") return (w ? w + ", " : "") + (month.length > 3 ? "d 'de' MMMM" + (year ? " 'de' yyyy" : "") : "d " + month + (year || ""));
        if (yearLeads(lang)) return (year ? "yyyy年" : "") + "M月d日" + (w ? (w.length > 3 ? " " + w : "(" + w + ")") : "");
        return all;
    });
}
// Whether a language says the year before the month, each with its own mark: 2026年12月.
function yearLeads(language) { return /^(ja|zh)/i.test(String(language || "")); }
// Whether a language's long date names the month before the day: "December 22", 12月22日.
function monthLeads(longFormat) {
    const full = String(longFormat || "").replace(/d{3,4}/g, "");
    return full.indexOf("M") >= 0 && full.indexOf("M") < full.indexOf("d");
}

// A day as someone types it in their own language ("22. Dez. 2026", "22 de diciembre", "1er mars", "12月22日",
// "22.12.2026", "morgen", "Freitag"), in the words Takumi's commands read ("22 December 2026", "22 December",
// "tomorrow", "friday"). What is not understood, and what the commands read already (2026-12-22, next monday), comes
// back as it was typed. names: { months: [[every way a month is written] x 12], days: [[…] x 7, from Sunday], today,
// tomorrow }; monthFirst says how 12/11 is read.
const MONTHS = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"];
const DAYS = ["sunday", "monday", "tuesday", "wednesday", "thursday", "friday", "saturday"];
const BETWEEN = ["de", "del", "do", "el", "le", "la", "am", "den", "der", "em", "no", "on", "the", "of", "tarehe", "ya", "mwezi"];
function bare(s) {
    return String(s ?? "").toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, "").replace(/[.,]/g, " ").replace(/\s+/g, " ").trim();
}
// The one of these a word names: said in full, or its first three letters and more. -1 for none, or for several.
function named(lists, word) {
    const all = lists.map(l => l.map(bare).filter(s => s !== ""));
    const whole = all.findIndex(l => l.indexOf(word) >= 0);
    if (whole >= 0 || word.length < 3) return whole;
    const start = all.map((l, i) => l.some(s => s.indexOf(word) === 0) ? i : -1).filter(i => i >= 0);
    return start.length === 1 ? start[0] : -1;
}
function plain(text, names, monthFirst) {
    const typed = String(text ?? "").trim();
    const say = (y, m, d) => m >= 1 && m <= 12 && d >= 1 && d <= 31 ? d + " " + MONTHS[m - 1] + (y ? " " + y : "") : typed;
    let f = typed.match(/^(?:(\d{4})\s*年\s*)?(\d{1,2})\s*月\s*(\d{1,2})\s*[日号]?(?:\s*[(（]?\s*[^\s()（）\d]{1,3}\s*[)）]?)?$/);
    if (f) return say(f[1], +f[2], +f[3]);
    f = typed.match(/^(\d{4})\s?[.\/]\s?(\d{1,2})\s?[.\/]\s?(\d{1,2})\.?$/);
    if (f) return say(f[1], +f[2], +f[3]);
    f = typed.match(/^(\d{1,2})\s?[.\/]\s?(\d{1,2})(?:\s?[.\/]\s?(\d{4})?)?$/);
    if (f) {
        const month = monthFirst ? +f[1] : +f[2], day = monthFirst ? +f[2] : +f[1];
        return month > 12 && day <= 12 ? say(f[3], day, month) : say(f[3], month, day);     // 22/12 is the 22nd anywhere
    }
    const line = bare(typed);
    if (line === "") return typed;
    if (line === bare(names.today)) return "today";
    if (line === bare(names.tomorrow)) return "tomorrow";
    const week = named(names.days, line);
    if (week >= 0) return DAYS[week];
    const months = names.months.map((l, i) => l.concat(MONTHS[i]));
    let y = "", m = -1, d = 0;
    for (const word of line.split(" ")) {
        const number = word.match(/^(\d{1,2})(st|nd|rd|th|er|o|a|º|ª|°)?$/);
        if (number && d === 0) d = +number[1];
        else if (/^\d{4}$/.test(word) && y === "") y = word;
        else if (m < 0 && named(months, word) >= 0) m = named(months, word);
        else if (BETWEEN.indexOf(word) < 0 && named(names.days, word) < 0) return typed;
    }
    return m >= 0 && d > 0 ? say(y, m + 1, d) : typed;
}
if (typeof module !== "undefined") module.exports = { weekdayInitial, dayMonth: dayMonth, inOrder: inOrder, monthLeads: monthLeads, yearLeads: yearLeads, plain: plain };
