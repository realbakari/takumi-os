.pragma library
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
if (typeof module !== "undefined") module.exports = { dayMonth: dayMonth };
