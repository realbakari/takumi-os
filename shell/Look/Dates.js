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
// A date the shell asks for in the English order ("ddd d MMM", "d MMMM yyyy", with a time after it or not), in the
// order and with the marks of the language: "Di 22. Dez", "22 de diciembre de 2026", "12月22日(火)".
function inOrder(form, language) {
    const lang = String(language || "").slice(0, 2).toLowerCase();
    return String(form).replace(/(d{3,4} )?\bd (M{3,4})( yyyy)?/, (all, week, month, year) => {
        const w = (week || "").trim();
        if (lang === "de") return (w ? w + (w.length > 3 ? ", " : " ") : "") + "d. " + month + (year || "");
        if (lang === "es" || lang === "pt") return (w ? w + ", " : "") + (month.length > 3 ? "d 'de' MMMM" + (year ? " 'de' yyyy" : "") : "d " + month + (year || ""));
        if (lang === "ja" || lang === "zh") return (year ? "yyyy年" : "") + "M月d日" + (w ? (w.length > 3 ? " " + w : "(" + w + ")") : "");
        return all;
    });
}
if (typeof module !== "undefined") module.exports = { dayMonth: dayMonth, inOrder: inOrder };
