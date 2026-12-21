.pragma library
// What `takumi calendar list` says about a thing in a calendar, in the person's language. The command writes finished
// English ("All day, day 2 of 3", "Every 2 weeks, until 3 March 2027", "Ana Silva’s birthday"), which is what a
// terminal and an agent read; the windows and Today say the same through Words, handed in as W (W.tr, W.n, W.date,
// W.locale, W.code). In English nothing changes, and a sentence not known here stays as it came. test/calendar.
const MONTHS = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"];
const DAYS = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"];

// "3 March 2027", or "3 March" of the year given, as a Date at noon; null when it is not a day.
function day(text, year) {
    const m = String(text || "").trim().match(/^(\d{1,2}) ([A-Z][a-z]+)(?: (\d{4}))?$/);
    return m && MONTHS.indexOf(m[2]) >= 0 ? new Date(Number(m[3] || year || new Date().getFullYear()), MONTHS.indexOf(m[2]), Number(m[1]), 12) : null;
}
function spokenDay(text, W) {
    const d = day(text);
    return d ? W.date(d, /\d{4}$/.test(text) ? "d MMMM yyyy" : "d MMMM") : text;
}
// A day in a field you type in. The command reads English names and 2026-12-31; in another language it is the figures.
function typed(text, W) {
    const d = W.code !== "" ? day(text) : null;
    const two = n => String(n).padStart(2, "0");
    return d ? d.getFullYear() + "-" + two(d.getMonth() + 1) + "-" + two(d.getDate()) : text;
}
function time(text, W) {
    let m;
    if (text === "All day") return W.tr("All day");
    if ((m = text.match(/^All day, day (\d+) of (\d+)$/))) return W.tr("All day, day {n} of {total}", { n: m[1], total: m[2] });
    if ((m = text.match(/^All day, (.+) – (.+)$/))) return W.tr("All day, {from} – {to}", { from: spokenDay(m[1], W), to: spokenDay(m[2], W) });
    if ((m = text.match(/^From (\d.*)$/))) return W.tr("From {time}", { time: m[1] });
    if ((m = text.match(/^Until (\d.*)$/))) return W.tr("Until {time}", { time: m[1] });
    if ((m = text.match(/^(\d+ [A-Z][a-z]+) (.+) – (\d+ [A-Z][a-z]+) (.+)$/))) return spokenDay(m[1], W) + " " + m[2] + " – " + spokenDay(m[3], W) + " " + m[4];
    return text;
}
function repeat(text, W) {
    const m = String(text || "").match(/^Every (?:(\d+) )?(weekday|day|week|month|year)s?(?: on ([A-Za-z, ]+?))?(?:, (\d+) times)?(?:, until (.+))?$/);
    if (!m) return text ? W.tr(text) : "";
    const n = Number(m[1] || 1);
    let out = m[2] === "weekday" ? W.tr("Every weekday")
        : m[2] === "day" ? (n === 1 ? W.tr("Every day") : W.tr("Every {n} days", { n: n }))
        : m[2] === "week" ? (n === 1 ? W.tr("Every week") : W.tr("Every {n} weeks", { n: n }))
        : m[2] === "month" ? (n === 1 ? W.tr("Every month") : W.tr("Every {n} months", { n: n }))
        : (n === 1 ? W.tr("Every year") : W.tr("Every {n} years", { n: n }));
    if (m[3]) {
        const names = m[3].split(/, | and /).filter(w => DAYS.indexOf(w) >= 0);
        const said = W.code === "" ? m[3] : names.map(w => W.locale.dayName(DAYS.indexOf(w), 0)).join(", ");   // 0: Locale.LongFormat
        out = W.tr("{repeat} on {days}", { repeat: out, days: said });
    }
    if (m[4]) out = W.n(Number(m[4]), "{repeat}, {n} time", "{repeat}, {n} times", { repeat: out });
    if (m[5]) out = W.tr("{repeat}, until {day}", { repeat: out, day: spokenDay(m[5], W) });
    return out;
}
// The choices for a repeat and an alert, and an alert's own label.
function choice(text, W) {
    switch (text) {
    case "Never": return W.tr("Never");
    case "None": return W.tr("None");
    case "At the time": return W.tr("At the time");
    case "10 minutes before": return W.tr("10 minutes before");
    case "1 hour before": return W.tr("1 hour before");
    case "1 day before": return W.tr("1 day before");
    }
    return /^Every /.test(text || "") ? repeat(text, W) : text ? W.tr(text) : "";
}
// "Today 3:00 PM", "Friday 15:00", "3 March 9:00 AM": when a reminder rings, or a calendar was last read.
function when(text, W) {
    const m = String(text || "").match(/^(Today|Tomorrow|Sunday|Monday|Tuesday|Wednesday|Thursday|Friday|Saturday|\d+ [A-Z][a-z]+(?: \d{4})?) (\d.*)$/);
    if (!m) return text;
    const at = DAYS.indexOf(m[1]);
    const said = m[1] === "Today" ? W.tr("Today") : m[1] === "Tomorrow" ? W.tr("Tomorrow") : at >= 0 ? W.locale.dayName(at, 0) : spokenDay(m[1], W);
    return W.tr("{day} {time}", { day: said, time: m[2] });
}
// One thing, as its row shows it. The command's own answer is left as it was.
function thing(i, W) {
    if (!i) return i;
    const out = Object.assign({}, i, { time: time(String(i.time || ""), W), repeat: repeat(i.repeat, W), alert: choice(i.alert, W) });
    if (i.title === "No title") out.title = W.tr("No title");
    if (i.source === "birthday") {
        out.who = String(i.title).replace(/’s birthday$/, "");   // what a place too narrow for the title says
        out.title = W.tr("{name}’s birthday", { name: out.who });
        const m = String(i.note || "").match(/^Turns (\d+)$/);
        if (m) out.note = W.tr("Turns {n}", { n: m[1] });
    }
    if (i.form) out.form = Object.assign({}, i.form, { day: typed(i.form.day, W), last: typed(i.form.last, W), until: typed(i.form.until, W),
        repeat_label: choice(i.form.repeat_label, W), alert_label: choice(i.form.alert_label, W) });
    return out;
}
if (typeof module !== "undefined") module.exports = { day, typed, time, repeat, choice, when, thing };
