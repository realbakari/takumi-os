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
    readonly property var dirs: [Quickshell.env("TAKUMI_WORDS") || "",
        String(Qt.resolvedUrl("../../default/words")).replace(/^file:\/\//, ""),
        String(Qt.resolvedUrl("../../../default/words")).replace(/^file:\/\//, ""),
        "/usr/share/takumi/default/words"].filter(d => d !== "")
    readonly property var tries: {
        const out = [];
        for (const c of W.codes(language)) for (const d of dirs) out.push({ code: c, path: d + "/" + c + ".json" });
        return out;
    }
    property int at: 0
    onTriesChanged: { at = 0; if (tries.length === 0) clear(); }
    // Every catalogue tried and none read: English.
    onAtChanged: if (at >= tries.length) clear()
    function clear() { catalog = {}; code = ""; }

    function tr(text, args) { return W.tr(catalog, text, args); }
    function n(count, one, other, args) { return W.plural(catalog, code, count, one, other, args); }

    FileView {
        path: words.at < words.tries.length ? words.tries[words.at].path : ""
        printErrors: false
        onLoaded: {
            let c = null;
            try { c = JSON.parse(text()); } catch (e) { c = null; }
            if (c && typeof c === "object") { words.code = words.tries[words.at].code; words.catalog = c; }
            else words.at++;
        }
        onLoadFailed: words.at++
    }
}
