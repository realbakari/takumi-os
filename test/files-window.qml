// Drive the same transitions as a Trash result followed by a Videos watcher update.
import QtQuick
import "Look"
import "Files"

FilesPage {
    id: page
    width: 1080
    height: 650
    store: FilesModel { id: browser }
    readonly property string filename: "Interview with authors and artists for new exhibition - edited version 12.mp4"
    readonly property string sizeLabel: browser.size(120160020)
    readonly property string cursor: browser.cursorName
    readonly property bool feedback: browser.last !== null
    readonly property string lensName: browser.lens

    function trash() {
        browser.go("/Trash", "");
        browser.words("The Trash is empty");
    }
    function videos() {
        browser.go("/Videos", "");
        const items = [filename, "Recording.mp4", "Walking in the mountains at sunset.mp4"].map((name, i) =>
            ({ name, hidden: false, kind: "video", ext: "mp4", size: 120160020 + i * 10000000, mtime: 1 }));
        browser.heard({ name: "Videos", folder: "/Videos", parent: "/", writable: true, disk: null, items });
        browser.lens = "grid";
        browser.pick(filename);
    }
    function downloaded() {
        browser.startSeek();
        browser.reveal("/Videos", [".new clip.mp4", filename], false);
        const waiting = !browser.loaded && !browser.seeking;
        browser.heard({ name: "Videos", folder: "/Videos", parent: "/", writable: true, disk: null,
            items: browser.items.concat([{ name: ".new clip.mp4", hidden: true, kind: "video", size: 120, mtime: 1 }]) });
        return waiting && browser.cursorName === ".new clip.mp4" && browser.chosenCount === 2;
    }
    function narrow() {
        Style.fontBase = 17;
        Style.reduceMotion = true;
        width = 410;
        height = 545;
    }
}
