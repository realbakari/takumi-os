// The words people bring from a Mac's System Settings, each typed into the Palette: its first row must be a real
// answer, never Ask. Runs the Palette's own pipeline under node, from the shell's files: the providers and their
// gates (shell/Core/Providers.qml, its `builtin` list and the big-change rule), the gallery's words
// (shell/Core/Open.qml), the ranking (shell/Look/Rank.js), and each provider's real command for its rows. Run by
// test/palette, which sets HOME, PATH and the fakes. See docs/palette.md.
"use strict";
const fs = require("fs");
const path = require("path");
const vm = require("vm");
const { execFileSync } = require("child_process");
const root = path.resolve(__dirname, "..");
// Rank.js as the shell loads it; its .pragma line is QML's, so it goes here, as in test/logic.js.
const rankBox = { module: { exports: {} } };
vm.runInNewContext(fs.readFileSync(path.join(root, "shell/Look/Rank.js"), "utf8").replace(/^\.pragma .*$/m, ""), rankBox);
const Rank = rankBox.module.exports;
const providersQml = fs.readFileSync(path.join(root, "shell/Core/Providers.qml"), "utf8");
const openQml = fs.readFileSync(path.join(root, "shell/Core/Open.qml"), "utf8");

// The QML's JavaScript, cut out by its markers and evaluated as it is written there.
function cut(text, start, end) {
    const i = text.indexOf(start);
    if (i < 0) throw new Error("not found: " + start);
    const j = text.indexOf(end, i + start.length);
    if (j < 0) throw new Error("no end for: " + start);
    return text.slice(i + start.length, j + end.length);
}
function hasAny(l, list) {
    const words = l.split(/\s+/);
    return list.some(k => l.includes(k) || words.some(w => w.length >= 2 && k.startsWith(w)));
}
const undoWord = "undo";   // Words.tr("Undo") in English
const letGoWord = "let go";   // Words.tr("Let go") in English
const builtin = eval("[" + cut(providersQml, "readonly property var builtin: [", "\n    ]"));
const bigChangeFits = eval("(function " + cut(providersQml, "function bigChangeFits", "\n    }") + ")");
const gridFor = eval("(function gridFor" + cut(openQml, "function gridFor", "\n    }") + ")");
function gallery(q) {
    return gridFor(q).page === "themes";
}

function rows(argv) {
    let out = "";
    try { out = execFileSync(argv[0], argv.slice(1), { encoding: "utf8", timeout: 60000, stdio: ["ignore", "pipe", "ignore"] }); }
    catch (e) { out = e.stdout || ""; }
    return out.split("\n").filter(l => l.trim()).map(l => { try { return JSON.parse(l); } catch (e) { return null; } }).filter(r => r);
}
function shaped(prov, r) {
    return Object.assign({}, r, { provider: prov.kind, kind: r.kind ?? prov.kind, score: (r.score ?? 0.5) * prov.weight });
}
// The catalogues the shell keeps, read once as it does (an empty query), then filtered by each query.
const cached = {};
for (const prov of builtin) if (prov.cached) cached[prov.cached] = rows(prov.cmd("")).map(r => shaped(prov, r));
const topics = rows(["takumi", "palette", "index", "topics"]);

// What the Palette's list starts with for a query, as Providers.refresh() and Open.grouped() build it.
function first(query) {
    const q = query.trim(), l = Rank.fold(q);
    if (gallery(l) || gallery(Rank.subject(l))) return { title: "the theme gallery", kind: "Gallery" };
    if (Rank.settingsQuery(q)) return topics[0];
    let acc = [];
    for (const words of [q, Rank.subject(q)]) if (words && !acc.length)
        for (const prov of builtin) if (prov.cached) for (const r of cached[prov.cached]) if (Rank.matches(r, words) && bigChangeFits(r, words)) acc.push(r);
    for (const prov of builtin) {
        if (prov.cached) continue;
        if (prov.kind === "Yours" || (prov.accept && !prov.accept(q, l))) continue;
        acc = acc.concat(rows(prov.cmd(q)).map(r => shaped(prov, r)).filter(r => bigChangeFits(r, q)));
    }
    if (q.includes(" ")) acc.push({ id: "intent:" + q, title: q, kind: "Intent", score: 0.3 });
    const ranked = Rank.rank(acc, q, {});
    return ranked.find(r => r.kind !== "Intent") ?? ranked[0] ?? null;
}

// Each word, and what its first row must be: a pattern over "<kind> <id> <title>", or just not Ask.
const words = [
    ["update", /Update update:/], ["software update", /Update update:/], ["upgrade", /Update update:/],
    ["dark mode", /Gallery/], ["light mode", /Gallery/], ["appearance", /Gallery/], ["wallpaper", /Gallery/],
    ["privacy", /Privacy privacy:/], ["camera", /Privacy privacy:/], ["location", /Privacy privacy:/],
    ["screenshot permission", /Privacy privacy:/], ["microphone", /./], ["permissions", /Privacy privacy:/],
    ["login items", /Login login/], ["open at login", /Login login/],
    ["wifi", /./], ["bluetooth", /./], ["sound", /./], ["volume", /./], ["display", /./], ["brightness", /./],
    ["night shift", /Display display:night|Setting/], ["night light", /./], ["battery", /./], ["sleep", /./], ["keyboard", /./],
    ["trackpad", /./], ["mouse", /./], ["accessibility", /./], ["zoom", /./], ["notifications", /./],
    ["do not disturb", /./], ["focus", /./], ["firewall", /./], ["password", /./], ["language", /./],
    ["time zone", /./], ["date", /Time time:/], ["default browser", /./], ["fonts", /./], ["printers", /./],
    ["security", /Security security:firewall/], ["app", /App apps:get/], ["lock screen", /./],
    ["screen saver", /./], ["sharing", /./], ["storage", /./], ["about this mac", /About/],
    ["settings", /Topic topic:wifi/], ["system settings", /Topic topic:wifi/], ["open settings", /Topic topic:wifi/],
    // What each is called comes first, whatever else answers to the word.
    ["lock", /Lock screen/], ["turn off", /Shut down/], ["shut down", /Shut down/], ["restart", /Restart/],
    // A person's own sentences.
    ["take a screenshot", /screen shot/], ["take a photo", /photo/i], ["play music", /music/i], ["sign a pdf", /sign/i],
    ["make text bigger", /[Tt]ext/], ["empty the trash", /files empty/], ["turn up the volume", /./], ["change wallpaper", /Gallery/],
    ["change my password", /./]
];
// A big change answers to its title and keywords, never its subtitle: "wifi" no longer finds Erase this computer
// for its "saved Wi-Fi", and its own words still do.
let failed = 0;
const erase = cached.commands.find(r => r.id === "cmd:settings erase");
const finds = q => Rank.matches(erase, q) && bigChangeFits(erase, q);
// The Privacy & security page keeps all five rows for every way of saying it, a big change among them.
for (const q of ["security", "privacy & security", "privacy and security"]) {
    const page = rows(["takumi", "palette", "security", q]).filter(r => Rank.matches(r, q) && bigChangeFits(Object.assign({}, r, { risk: 2 }), q));
    if (page.length !== 5) { console.log(`   FAIL: "${q}" keeps ${page.length} of the five Privacy & security rows`); failed++; }
}
if (!erase || finds("wifi") || finds("wi-fi") || !finds("erase") || !finds("accounts")) { console.log("   FAIL: Erase this computer answers to its subtitle, or not to its own words"); failed++; }
// The right button on a reading in the capsule opens the Palette with "Let go": the readings must be asked for it.
if (!builtin.find(p => p.kind === "Capsule").accept("Let go", "let go")) { console.log('   FAIL: "Let go" does not ask for the readings kept in the capsule'); failed++; }
for (const [word, want] of words) {
    const r = first(word);
    const said = r ? `${r.kind ?? ""} ${r.id ?? ""} ${r.title ?? ""}` : "nothing";
    if (process.env.SHOW_WORDS) console.log(`   ${word} → ${said}`);
    if (!r || r.kind === "Intent" || !want.test(said)) { console.log(`   FAIL: "${word}" leads with ${said}`); failed++; }
}
console.log(`   ${words.length} settings words, each with a real first row`);
process.exit(failed ? 1 : 0);
