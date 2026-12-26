// The guide's pages and where you are in them. `takumi guide serve` hands over every page once, then answers what is
// looked up, so the ranking is the one the Palette and the assistant have (lib/guide.py). See docs/writing-the-guide.md.
import QtQuick
import Quickshell
import Quickshell.Io

QtObject {
    id: model
    property var groups: []                  // [{ title, pages: [{ id, title, what, blocks }] }]
    property bool loaded: false
    property string failed: ""               // why the pages could not be read
    readonly property var pages: groups.reduce((all, g) => all.concat(g.pages.map(p => Object.assign({ group: g.title }, p))), [])

    property string at: ""                   // the page on show; "" the front
    property string section: ""              // and the heading asked for
    readonly property var page: pages.find(p => p.id === at) ?? null
    readonly property var next: {
        const i = pages.findIndex(p => p.id === at);
        return i >= 0 && i + 1 < pages.length && pages[i + 1].group === pages[i].group ? pages[i + 1] : null;
    }
    property var behind: []                  // where you came from, and where Back came from
    property var ahead: []
    signal arrived()                         // a page or a section was asked for, also the one on show

    // --- Looking something up
    property string asked: ""
    property string answered: ""             // what `found` answers
    property var found: []
    readonly property bool looking: asked !== "" && answered !== asked
    function look(words) {
        asked = words.trim();
        if (asked === "") { found = []; answered = ""; }
        else if (loaded) serve.write(asked + "\n");
    }

    // "sound.md#media-keys", "sound", "#media-keys" (on this page): true when the guide has it.
    function go(link) {
        const parts = link.split("#"), name = parts[0].replace(/\.md$/, "") || (link.startsWith("#") ? at : ""), sec = parts[1] ?? "";
        const to = name === "README" ? "" : name;
        if (to !== "" && !pages.some(p => p.id === to)) return false;
        if (to !== at) { behind = behind.concat([{ at: at, section: section }]).slice(-50); ahead = []; }
        at = to; section = sec;
        arrived();
        return true;
    }
    function back() {
        if (!behind.length) return;
        ahead = [{ at: at, section: section }].concat(ahead);
        const to = behind[behind.length - 1];
        behind = behind.slice(0, -1);
        at = to.at; section = to.section;
        arrived();
    }
    function forward() {
        if (!ahead.length) return;
        behind = behind.concat([{ at: at, section: section }]);
        const to = ahead[0];
        ahead = ahead.slice(1);
        at = to.at; section = to.section;
        arrived();
    }

    // --- What a page's buttons do. The Palette opens with the words typed; the person presses Enter there.
    function tryOut(words) { Quickshell.execDetached(["takumi", "guide", "try", words]); }
    function askTakumi(words) { Quickshell.execDetached(["takumi", "ask", "open", words]); }

    // What was asked for before the pages were there.
    property string wanted: Quickshell.env("TAKUMI_GUIDE_PAGE") || ""
    function take(line) {
        let said;
        try { said = JSON.parse(line); } catch (e) { return; }
        if (said.book) {
            groups = said.book;
            loaded = true;
            if (wanted !== "") { go(wanted); behind = []; wanted = ""; }
            if (asked !== "") serve.write(asked + "\n");
        } else if (said.asked === asked) { found = said.found; answered = said.asked; }
    }
    function read() { failed = ""; serve.running = true; }
    property Process serve: Process {
        running: true
        stdinEnabled: true
        command: ["takumi", "guide", "serve"]
        stdout: SplitParser { onRead: line => model.take(line) }
        stderr: StdioCollector { id: said }
        onExited: code => { if (!model.loaded || code !== 0) { model.failed = said.text.trim() || "takumi guide serve: " + code; model.loaded = false; } }
    }
}
