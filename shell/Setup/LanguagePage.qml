// The first question: the language the apps and the desktop speak. The list starts on the firmware's guess
// (at a first start, on the one the computer was set up with); a pick turns the keyboard and the place to
// where its people mostly are, unless they were chosen already. Enter picks the row the arrows rest on;
// Enter on the chosen one goes on. The setup screen's own words follow the pick at once, where Takumi speaks
// the language (shell/Look/Words.qml); the rest of the setup stays in English.
import QtQuick
import QtQuick.Window
import "../Look"
import "../Parts"

Page {
    id: page
    key: "language"
    title: Words.tr("Which language?")
    detail: Words.tr("For the apps and the desktop. Type a language or a country to find yours.")
    back: ""
    // Beside the way on, a quiet one: Takumi itself, from the disc, before anything is installed (docs/iso.md).
    other: page.setup.lookOffered && page.setup.lookFits ? (page.setup.looking === "starting" ? Words.tr("Starting Takumi…") : Words.tr("Look around first")) : ""
    onGoOther: page.setup.lookAround()
    // Best first: a whole word of the name, then the language's code or a word that starts one, then anywhere
    // ("portuguese brazil" finds Portuguese (Brazil) before Portuguese (Portugal)).
    function score(words, name, code) {
        const parts = name.toLowerCase().split(/[^a-z0-9À-ɏ]+/).filter(w => w);
        let total = 0;
        for (const w of words) {
            if (parts.indexOf(w) >= 0) total += 3;
            else if (code.startsWith(w)) total += 2;
            else if (parts.some(p => p.startsWith(w))) total += 2;
            else if (name.toLowerCase().indexOf(w) >= 0) total += 1;
            else return 0;
        }
        return total;
    }
    readonly property var found: {
        const q = search.text.trim().toLowerCase();
        if (!q) return page.setup.languages;
        const words = q.split(/\s+/);
        return page.setup.languages
            .map((l, i) => ({ item: l, i: i, s: page.score(words, l.name + " " + (l.own || ""), l.code.toLowerCase()) }))
            .filter(r => r.s > 0)
            .sort((a, b) => b.s - a.s || a.i - b.i)
            .map(r => r.item);
    }
    function settle() {
        const i = found.findIndex(l => l.code === page.setup.locale);
        list.currentIndex = i >= 0 && !search.text ? i : 0;
        list.positionViewAtIndex(list.currentIndex, ListView.Center);
    }
    function pick() {
        const l = found[list.currentIndex];
        if (!l) { page.tryGo(); return; }
        if (l.code === page.setup.locale) page.tryGo(); else page.setup.pickLanguage(l);
    }
    // After the list has its new rows, or it scrolls the old ones.
    onFoundChanged: Qt.callLater(settle)
    onShown: { search.input.forceActiveFocus(); settle(); }

    Field {
        id: search
        width: parent.width
        hint: Words.tr("Search languages")
        onAccepted: page.pick()
        onUp: list.currentIndex = Math.max(0, list.currentIndex - 1)
        onDown: list.currentIndex = Math.min(page.found.length - 1, list.currentIndex + 1)
    }
    ListView {
        id: list
        width: parent.width
        // Six rows, fewer on a short screen, so the glass always fits.
        height: Math.min(Style.setupList, Math.max(Style.rowHeight * 3, Window.height - Style.space(page.setup.lookOffered ? 630 : 580)))
        clip: true
        model: page.found
        boundsBehavior: Flickable.StopAtBounds
        highlightMoveDuration: Style.glide
        delegate: ChoiceRow {
            beside: true
            required property var modelData
            required property int index
            title: modelData.name
            detail: modelData.own || ""
            chosen: modelData.code === page.setup.locale
            lit: index === list.currentIndex
            onClicked: { list.currentIndex = index; page.setup.pickLanguage(modelData); }
        }
        Label {
            anchors.centerIn: parent
            visible: page.found.length === 0 && page.setup.languages.length > 0
            text: Words.tr("No language by that name")
            dim: Style.textDim
        }
    }
    Label {
        width: parent.width
        wrapMode: Text.WordWrap; elide: Text.ElideNone
        // Whether Takumi itself speaks it: the setup has just changed to it, or stays in English and says so.
        text: page.setup.spoken ? Words.tr("Takumi starts in {language}.", { language: page.setup.localeOwn || page.setup.localeName })
            : "Takumi starts in " + page.setup.localeName + ". Its own words stay in English for now: the apps speak " + page.setup.localeName + "."  // words: English only
        dim: Style.textMicro
        font.pixelSize: Style.caption
    }
    // What looking around is, or why it cannot start, in the same quiet words.
    Label {
        width: parent.width
        visible: text !== ""
        wrapMode: Text.WordWrap; elide: Text.ElideNone
        text: !page.setup.lookOffered ? ""
            : !page.setup.lookFits ? Words.tr("Looking around first needs 4 GB of memory; this computer has {size} GB.", { size: Words.figure(page.setup.facts.memory / 1024, 1) })
            : page.setup.looking !== "" && page.setup.looking !== "starting" ? Words.tr(page.setup.looking) + "."
            : Words.tr("Look around first runs Takumi from the USB stick, in memory. Nothing on this computer changes, and Install Takumi brings you back here.")
        color: page.setup.looking !== "" && page.setup.looking !== "starting" ? Theme.dangerText : Theme.withAlpha(Theme.foreground, Style.textMicro)
        font.pixelSize: Style.caption
    }
}
