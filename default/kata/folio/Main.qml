import QtQuick
import QtCore as Core
import Quickshell
import Quickshell.Io
import "Takumi/Look"
import "Takumi/Shared"
import "Takumi/Kata" as Kata
import "Bible.js" as Bible

ShellRoot {
    id: root
    IpcHandler {
        target: "folio"
        function front(): void { window.visible = true; window.requestActivate(); }
    }

    property var books: []
    property var searchIndex: null
    property string loadState: "loading"
    property string loadError: ""

    property int book: 0
    property int chapter: 0
    property int highlightVerse: -1
    property string panel: ""
    property bool libraryPreferred: true
    property real textScale: 1.0

    property string query: ""
    property var outcome: Bible.emptyOutcome("")

    readonly property bool ready: loadState === "ready"
    readonly property var currentBook: ready && book >= 0 && book < books.length ? books[book] : null
    readonly property var verses: currentBook && chapter >= 0 && chapter < currentBook.chapters.length ? currentBook.chapters[chapter] : []
    readonly property var previousPlace: ready ? Bible.neighborChapter(books, book, chapter, -1) : null
    readonly property var nextPlace: ready ? Bible.neighborChapter(books, book, chapter, 1) : null
    readonly property real baseSize: {
        var p = Qt.application.font.pixelSize;
        if (!(p > 0))
            p = Qt.application.font.pointSize > 0 ? Qt.application.font.pointSize * 4 / 3 : 14;
        return p;
    }
    readonly property real readingSize: Math.round(Math.max(15, baseSize * 1.3) * textScale)

    readonly property real interfaceSize: Style.space(18)
    readonly property var marks: ready ? Bible.savedPlaces(saved.bookmarks, books) : []
    readonly property string currentKey: Bible.keyFor(book, chapter, saved.verse)

    function toggleBookmark(v) {
        if (!ready || v < 0 || v >= verses.length)
            return;
        saved.verse = v;
        reader.anchorVerse = v;
        highlightVerse = v;
        var key = Bible.keyFor(book, chapter, v);
        var next = marks.filter(function (k) { return k !== key; });
        if (next.length === marks.length)
            next.unshift(key);
        saved.bookmarks = JSON.stringify(next);
        saved.sync();
    }

    function commands() {
        if (!ready) return [];
        var entries = [
            {key: "books", label: "Books and chapters", detail: "Ctrl+L"},
            {key: "search", label: "Search the Bible", detail: "Ctrl+F"},
            {key: "mark", label: (marks.indexOf(currentKey) < 0 ? "Bookmark " : "Remove bookmark · ") + Bible.formatReference(books, book, chapter, saved.verse), detail: "Ctrl+D", enabled: verses.length > 0},
            {key: "larger", label: "Larger text", detail: "Ctrl++", enabled: textScale < 1.8},
            {key: "smaller", label: "Smaller text", detail: "Ctrl+−", enabled: textScale > 0.8},
            {key: "reset", label: "Reset text size", detail: "Ctrl+0"},
            {key: "prev", label: "Previous chapter", detail: placeLabel(previousPlace), enabled: !!previousPlace},
            {key: "next", label: "Next chapter", detail: placeLabel(nextPlace), enabled: !!nextPlace}
        ];
        marks.forEach(function (key) {
            var loc = key.split(":").map(Number);
            entries.push({key: "jump:" + key, label: Bible.formatReference(root.books, loc[0], loc[1], loc[2]), detail: "Bookmarks"});
        });
        return entries;
    }

    function handleCommand(key) {
        if (key === "books") {
            showLibrary();
            return;
        }
        if (key === "search") {
            openSearch();
            return;
        }
        if (stage.overlay) panel = "";
        if (key === "mark") toggleBookmark(saved.verse);
        else if (key === "larger") setScale(textScale + 0.1);
        else if (key === "smaller") setScale(textScale - 0.1);
        else if (key === "reset") setScale(1);
        else if (key === "prev") step(-1);
        else if (key === "next") step(1);
        else if (key.indexOf("jump:") === 0 && marks.indexOf(key.slice(5)) >= 0) {
            var loc = key.slice(5).split(":").map(Number);
            goTo(loc[0], loc[1], loc[2], true);
        }
        reader.focusReader();
    }

    function placeLabel(place) {
        if (!place || !books[place.book])
            return "";
        return books[place.book].name + " " + (place.chapter + 1);
    }

    function fail(message) {
        loadError = message;
        loadState = "error";
    }

    function retry() {
        loadError = "";
        loadState = "loading";
        source.reload();
    }

    function ingest(raw) {
        var data;
        try {
            data = JSON.parse(raw);
        } catch (e) {
            fail("The bundled bible.json is not valid JSON.");
            return;
        }
        var problem = Bible.validateBooks(data);
        if (problem !== "") {
            fail(problem);
            return;
        }
        bookModel.clear();
        for (var i = 0; i < data.length; i++) {
            bookModel.append({
                name: String(data[i].name),
                chapters: data[i].chapters.length,
                bookIndex: i,
                testament: data.length === 66 ? (i < 39 ? "Old Testament" : "New Testament") : "Books"
            });
        }
        searchIndex = Bible.buildIndex(data);
        books = data;
        var place = Bible.clampPlace(data, saved.book, saved.chapter, saved.verse);
        book = place.book;
        chapter = place.chapter;
        saved.verse = place.verse;
        highlightVerse = -1;
        loadState = "ready";
        panel = stage.wide && libraryPreferred ? "library" : "";
        reader.show(place.verse, "top");
        Qt.callLater(reader.focusReader);
    }

    function goTo(b, c, v, highlight) {
        if (!ready)
            return;
        var place = Bible.clampPlace(books, b, c, v);
        book = place.book;
        chapter = place.chapter;
        highlightVerse = highlight ? place.verse : -1;
        saved.book = place.book;
        saved.chapter = place.chapter;
        saved.verse = place.verse;
        reader.show(place.verse, highlight ? "center" : "top");
    }

    function step(direction) {
        var place = direction < 0 ? previousPlace : nextPlace;
        if (place)
            goTo(place.book, place.chapter, 0, false);
    }

    function chooseChapter(b, c) {
        if (!stage.wide)
            panel = "";
        goTo(b, c, 0, false);
        reader.focusReader();
    }

    function openResult(b, c, v) {
        if (!stage.wide)
            panel = "";
        goTo(b, c, v, true);
        if (!stage.wide)
            reader.focusReader();
    }

    function editQuery(text) {
        query = text;
        // A previous result must not accept Down or a click during the typing delay.
        outcome = Bible.emptyOutcome(text);
        if (text.trim() === "") {
            searchDelay.stop();
        } else {
            searchDelay.restart();
        }
    }

    function runSearch() {
        if (!ready)
            return;
        outcome = Bible.search(books, searchIndex, query, 400);
    }

    function submit(text) {
        query = text;
        searchDelay.stop();
        runSearch();
        var jump = outcome.jump;
        if (outcome.kind === "reference" && jump) {
            if (!stage.wide)
                panel = "";
            goTo(jump.book, jump.chapter, jump.verse, jump.highlight);
            reader.focusReader();
        } else if (outcome.results.length === 1) {
            var only = outcome.results[0];
            openResult(only.book, only.chapter, only.verse);
            reader.focusReader();
        } else if (outcome.results.length > 0) {
            finder.focusResults();
        }
    }

    function openSearch() {
        if (!ready)
            return;
        panel = "search";
        Qt.callLater(finder.focusInput);
    }

    function closeSearch() {
        panel = stage.wide && libraryPreferred ? "library" : "";
        reader.focusReader();
    }

    function showLibrary() {
        if (!ready)
            return;
        if (stage.wide) {
            libraryPreferred = true;
            saved.libraryOpen = true;
        }
        panel = "library";
        shelf.focusCurrent();
    }

    function toggleLibrary() {
        if (!ready)
            return;
        if (panel === "library") {
            panel = "";
            if (stage.wide) {
                libraryPreferred = false;
                saved.libraryOpen = false;
            }
            reader.focusReader();
        } else {
            showLibrary();
        }
    }

    function dismissPanel() {
        if (!ready)
            return;
        if (panel === "search") {
            closeSearch();
            return;
        }
        if (panel === "library" && (!stage.wide || shelf.activeFocus)) {
            if (!stage.wide)
                panel = "";
            reader.focusReader();
            return;
        }
        if (highlightVerse >= 0)
            highlightVerse = -1;
    }

    function setScale(value) {
        reader.finishScroll();
        textScale = Math.max(0.8, Math.min(1.8, Math.round(value * 20) / 20));
        saved.textScale = textScale;
        reader.show(saved.verse, "center");
    }

    onPanelChanged: if (panel === "library") shelf.reveal()

    Component.onCompleted: {
        libraryPreferred = saved.libraryOpen;
        var s = Number(saved.textScale);
        textScale = isNaN(s) ? 1.0 : Math.max(0.8, Math.min(1.8, s));
    }

    Core.Settings {
        id: saved
        location: Quickshell.env("TAKUMI_FOLIO_STATE") || Qt.resolvedUrl("state.ini")
        property int book: 0
        property int chapter: 0
        property int verse: 0
        property string bookmarks: "[]"
        property bool libraryOpen: true
        property real textScale: 1.0
    }

    FileView {
        id: source
        path: decodeURIComponent(Qt.resolvedUrl("bible.json").toString().replace(/^file:\/\//, ""))
        onLoaded: root.ingest(text())
        onLoadFailed: error => root.fail("bible.json could not be opened from the project folder.")
    }

    Timer {
        id: searchDelay
        interval: 220
        repeat: false
        onTriggered: root.runSearch()
    }

    AppWindow {
        id: window
        title: Quickshell.env("TAKUMI_PROJECT_NAME")
        heading: title
        color: Theme.background
        preferredWidth: 1180
        preferredHeight: 820
        minimumSize: Qt.size(Style.space(320), Style.space(380))
        onVisibleChanged: if (!visible) { reader.finishScroll(); saved.sync(); Qt.quit(); }

        actions: Component {
            Row {
                spacing: Style.stepTight
                visible: root.ready
                enabled: !picker.opened
                Kata.Verb {
                    visible: stage.width >= Style.space(474)
                    text: root.panel === "library" ? "Hide books" : "Books"
                    flat: true
                    small: true
                    onClicked: root.toggleLibrary()
                }
                Kata.Verb {
                    visible: stage.width >= Style.space(474)
                    text: root.panel === "search" ? "Close search" : "Search"
                    flat: true
                    small: true
                    onClicked: root.panel === "search" ? root.closeSearch() : root.openSearch()
                }
                Kata.Verb {
                    text: stage.width >= Style.space(620) ? "Commands  Ctrl+K" : "Commands"
                    flat: true
                    small: true
                    onClicked: picker.show()
                }
            }
        }

        Item {
            id: stage
            enabled: !picker.opened
            anchors.fill: parent

            readonly property bool wide: width >= Style.space(794)
            readonly property real sideWidth: wide ? Math.round(Math.min(Style.space(380), Math.max(Style.space(270), width * 0.27))) : width
            readonly property bool overlay: !wide && root.panel !== ""

            onWideChanged: {
                if (!root.ready)
                    return;
                if (!wide && root.panel === "library") {
                    root.panel = "";
                    reader.focusReader();
                } else if (wide && root.panel === "" && root.libraryPreferred)
                    root.panel = "library";
            }

            ListModel {
                id: bookModel
            }

            Shortcut {
                sequences: [StandardKey.Find]
                enabled: root.ready && !picker.opened
                onActivated: root.openSearch()
            }
            Shortcut {
                sequence: "Ctrl+D"
                enabled: root.ready && !picker.opened && !stage.overlay
                onActivated: { reader.finishScroll(); root.toggleBookmark(saved.verse); }
            }
            Shortcut {
                enabled: root.ready && !picker.opened
                sequence: "Escape"
                onActivated: root.dismissPanel()
            }
            Shortcut {
                sequence: "Ctrl+L"
                enabled: root.ready && !picker.opened
                onActivated: {
                    if (root.panel === "library" && shelf.activeFocus) root.toggleLibrary();
                    else root.showLibrary();
                }
            }
            Shortcut {
                sequence: "Alt+Left"
                enabled: root.ready && !picker.opened && !stage.overlay
                onActivated: root.step(-1)
            }
            Shortcut {
                sequence: "Alt+Right"
                enabled: root.ready && !picker.opened && !stage.overlay
                onActivated: root.step(1)
            }
            Shortcut {
                sequences: [StandardKey.ZoomIn, "Ctrl+="]
                enabled: root.ready && !picker.opened
                onActivated: root.setScale(root.textScale + 0.1)
            }
            Shortcut {
                sequences: [StandardKey.ZoomOut]
                enabled: root.ready && !picker.opened
                onActivated: root.setScale(root.textScale - 0.1)
            }
            Shortcut {
                sequence: "Ctrl+0"
                enabled: root.ready && !picker.opened
                onActivated: root.setScale(1.0)
            }

            StatusView {
                anchors.fill: parent
                visible: !root.ready
                phase: root.loadState
                message: root.loadError
                bodySize: root.interfaceSize
                onRetryRequested: root.retry()
            }

            Item {
                id: desk
                anchors.fill: parent
                visible: root.ready

                Rectangle {
                    id: side
                    x: 0
                    width: stage.sideWidth
                    height: parent.height
                    visible: root.panel !== ""
                    color: Theme.surface
                    clip: true

                    Library {
                        id: shelf
                        anchors.fill: parent
                        visible: root.panel === "library"
                        model: bookModel
                        currentBook: root.book
                        currentChapter: root.chapter
                        bodySize: root.interfaceSize
                        showClose: !stage.wide
                        onChosen: (b, c) => root.chooseChapter(b, c)
                        onCloseRequested: root.toggleLibrary()
                    }

                    SearchPanel {
                        id: finder
                        anchors.fill: parent
                        visible: root.panel === "search"
                        query: root.query
                        outcome: root.outcome
                        bodySize: root.interfaceSize
                        onQueryEdited: text => root.editQuery(text)
                        onSubmitted: text => root.submit(text)
                        onOpened: (b, c, v) => root.openResult(b, c, v)
                        onCloseRequested: root.closeSearch()
                    }
                }

                Rectangle {
                    x: side.width
                    width: 1
                    height: parent.height
                    visible: stage.wide && side.visible
                    color: Theme.tint(Style.lineHair)
                }

                Reader {
                    id: reader
                    x: stage.wide && side.visible ? side.width + 1 : 0
                    width: parent.width - x
                    height: parent.height
                    visible: !stage.overlay
                    enabled: !stage.overlay
                    bookName: root.currentBook ? root.currentBook.name : ""
                    chapterNumber: root.chapter + 1
                    chapterCount: root.currentBook ? root.currentBook.chapters.length : 0
                    verses: root.verses
                    highlightVerse: root.highlightVerse
                    markedPlaces: root.marks
                    bookIndex: root.book
                    onBookmarkRequested: verseIndex => root.toggleBookmark(verseIndex)
                    bodySize: root.readingSize
                    previousLabel: root.placeLabel(root.previousPlace)
                    nextLabel: root.placeLabel(root.nextPlace)
                    onPreviousRequested: root.step(-1)
                    onNextRequested: root.step(1)
                    onVerseShown: index => saved.verse = index
                    onLocationRequested: root.showLibrary()
                }
            }
        }
        Kata.ActionSearch {
            id: picker
            anchors.fill: parent
            visible: root.ready
            actions: root.commands()
            onOpenedChanged: if (opened) reader.finishScroll()
            hint: "Commands and bookmarks"
            onChosen: key => root.handleCommand(key)
        }
    }
}
