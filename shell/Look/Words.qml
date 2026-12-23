pragma Singleton
// Takumi's own words in the person's language: Words.tr("Search languages"), Words.tr("Connected to {name}",
// { name: ssid }), Words.n(3, "{n} update waits", "{n} updates wait"). The catalogue is read once; a binding
// that calls tr() or n() follows `catalog`, so setting `language` (the setup screen does, as a language is
// picked) changes every word on the screen at once, without starting again. A sentence the catalogue lacks
// stays English. See docs/languages.md and shell/Look/Words.js.
import QtQuick
import Quickshell
import Quickshell.Io
import "Words.js" as W
import "Dates.js" as Dates

Singleton {
    id: words
    // A locale ("de_DE.UTF-8") or a catalogue's code ("de"). The session's, as the commands read it.
    property string language: W.fromEnv(Quickshell.env("TAKUMI_LANGUAGE"), Quickshell.env("LANGUAGE"), Quickshell.env("LC_ALL"),
                                        Quickshell.env("LC_MESSAGES"), Quickshell.env("LANG"))
    // The catalogue in use and its code; empty for English.
    property var catalog: ({})
    property string code: ""

    // Where the catalogues are: TAKUMI_WORDS, the tree beside the shell (an app reaches Look through its own
    // link, one folder deeper), or installed.
    // From the folder of the shell or app that runs: Qt.resolvedUrl gives one dead address for everything outside it
    // (Quickshell 0.3.2). Each place once: with the same path twice running the reader has nothing new to read, and
    // stopped there, in English, before the installed catalogue.
    readonly property var dirs: [Quickshell.env("TAKUMI_WORDS") || "",
        Quickshell.shellDir + "/../default/words", Quickshell.shellDir + "/../../default/words",
        "/usr/share/takumi/default/words"].filter((d, i, all) => d.charAt(0) === "/" && all.indexOf(d) === i)
    readonly property var tries: {
        const out = [];
        for (const c of W.codes(language)) for (const d of dirs) out.push({ code: c, path: d + "/" + c + ".json" });
        return out;
    }
    property int at: 0
    onTriesChanged: { at = 0; if (tries.length === 0) clear(); }
    // Every catalogue tried and none read: English.
    onAtChanged: if (at >= tries.length) clear()
    // The next place, once the reader is done with this one: a path changed inside its own onLoadFailed is dropped by
    // Quickshell (0.3.2) and nothing more is said, so every window stayed in English when the first place had none.
    function next() { at++; }
    function clear() { catalog = {}; code = ""; }

    function tr(text, args) { return W.tr(catalog, text, args); }
    // Days and months by the same language as the words. Qt.formatDate with a form written out is always English, and
    // Qt.locale() alone is the formats' place, which can be another ("Formats: United States" under a German desktop).
    readonly property var locale: language ? Qt.locale(language) : Qt.locale()
    // A date in words, the form written as English orders it: date(d, "ddd d MMM"), date(d, "d MMMM yyyy"),
    // date(d, "MMMM yyyy").
    function date(d, form) { return locale.toString(d, Dates.inOrder(form, locale.name, locale.dateFormat(Locale.LongFormat))); }
    function weekdayInitial(i) { return Dates.weekdayInitial(locale.dayName(i, Locale.NarrowFormat), locale.dayName(i, Locale.ShortFormat)); }
    // A heading that draws the month large and the year quieter puts the year first where the language does (2026年 12月).
    readonly property bool yearFirst: Dates.yearLeads(locale.name)
    // The other way: a day typed in the person's language, in the words Takumi's commands read (Dates.js, plain).
    readonly property var dayNames: ({
        months: Array.from({ length: 12 }, (_, i) => [locale.standaloneMonthName(i, Locale.LongFormat), locale.monthName(i, Locale.LongFormat), locale.monthName(i, Locale.ShortFormat)]),
        days: Array.from({ length: 7 }, (_, i) => [locale.standaloneDayName(i, Locale.LongFormat), locale.dayName(i, Locale.LongFormat), locale.dayName(i, Locale.ShortFormat)]),
        today: tr("Today"), tomorrow: tr("Tomorrow") })
    function day(text) { return Dates.plain(text, dayNames, Dates.monthLeads(locale.dateFormat(Locale.LongFormat))); }

    function n(count, one, other, args) { return W.plural(catalog, code, count, one, other, args); }

    // Numbers as the formats in use write them, when those are set apart from the language (docs/languages.md, Formats),
    // or as the language does. lib/words.sh does the same for the commands.
    readonly property var numbers: {
        const apart = Quickshell.env("TAKUMI_LANGUAGE") ? "" : Quickshell.env("LC_ALL") || Quickshell.env("LC_NUMERIC");
        const place = apart ? Qt.locale(apart) : locale;
        return place.name === "C" ? Qt.locale("en_US") : place;
    }
    // A figure with its decimals: figure(1.5, 1) is "1.5", or "1,5". Without <places> it keeps the ones it has.
    function figure(v, places) { return W.figure(places === undefined ? v : Number(v).toFixed(places), numbers.decimalPoint); }
    // A part of a hundred: "82%", "82 %" in French and German.
    function percent(v, places) { return tr("{n}%", { n: figure(v, places) }); }
    // A whole number with its thousands told apart: "12,480", "12.480".
    function count(v) { return Number(v).toLocaleString(numbers, "f", 0); }
    // A size on the one scale Files has, powers of 1024, a decimal only under ten: "640 bytes", "14 KB", "3.2 MB". A
    // number and its unit stay on one line, here and in sizeSaid (a no-break space).
    function size(b) {
        if (b < 1024) return n(b, "{n} byte", "{n} bytes").replace(" ", "\u00a0");
        const units = [tr("KB"), tr("MB"), tr("GB"), tr("TB"), tr("PB")];
        let v = b, i = -1;
        while (v >= 1024 && i < units.length - 1) { v /= 1024; i++; }
        return figure(v, v < 10 ? 1 : 0) + "\u00a0" + units[i];
    }
    // A size a command wrote in English for a screen that may speak another language by now: "1.5 TB", "1,5 To".
    function sizeSaid(text) { const at = text.search(/\s/); return figure(text.slice(0, at)) + "\u00a0" + tr(text.slice(at + 1)); }

    FileView {
        path: words.at < words.tries.length ? words.tries[words.at].path : ""
        printErrors: false
        onLoaded: {
            let c = null;
            try { c = JSON.parse(text()); } catch (e) { c = null; }
            if (c && typeof c === "object") { words.code = words.tries[words.at].code; words.catalog = c; }
            else Qt.callLater(words.next);
        }
        onLoadFailed: Qt.callLater(words.next)
    }
}
