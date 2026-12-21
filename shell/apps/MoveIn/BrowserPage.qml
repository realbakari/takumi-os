// Bookmarks and passwords, into Firefox. Firefox takes them only from its own windows, so Move in gets the
// files ready (Chrome's, Edge's and Brave's bookmarks read straight from the old disk; the exports a person made
// on the old computer), opens Firefox, and says the two steps there. The passwords file holds every password in
// plain text: it is kept in memory only, and deleted, here and on the old computer, once Firefox has them.
import QtQuick
import "../Look"
import "../Parts"

Page {
    id: page
    key: "browser"
    title: Words.tr("Bookmarks and passwords")
    readonly property var marks: move.browserFound.filter(o => o.what === "bookmarks")
    readonly property var words: move.browserFound.filter(o => o.what === "passwords")
    readonly property bool found: marks.length + words.length > 0
    readonly property bool opened: move.prepared !== null
    detail: !found ? Words.tr("Neither Windows nor a Mac lets another computer read saved passwords, and Safari keeps its bookmarks its own way. Export them on the old computer, to its Desktop, then look again.")
        : Words.tr("Firefox, which Takumi comes with, takes them from its own windows. Open it, follow the steps, and come back.")
    next: !found ? Words.tr("Look again") : !opened ? Words.tr("Open Firefox") : words.length && !move.forgot ? Words.tr("Delete the passwords file") : Words.tr("Done")
    reason: found && opened && words.length && !move.forgot ? Words.tr("It holds every password in plain text") : ""
    reasonWaits: found && opened && words.length > 0 && !move.forgot
    other: found && opened ? Words.tr("Open Firefox again") : ""
    onGoOther: move.prepareBrowser()
    onGoBack: move.page = "what"
    onGo: {
        if (!found) move.loadBrowser();
        else if (!opened) move.prepareBrowser();
        else if (words.length && !move.forgot) move.forgetPasswords();
        else move.page = "what";
    }

    Column {
        width: parent.width
        spacing: Style.stepGroup
        // What was found.
        Repeater {
            model: page.marks.concat(page.words)
            delegate: ChoiceRow {
                keyboard: true
                required property var modelData
                compact: true
                enabled: false
                opacity: 1
                icon: modelData.what === "bookmarks" ? "globe" : "key"
                title: modelData.what === "bookmarks" ? Words.tr("{browser} bookmarks", { browser: modelData.from }) : Words.tr("{browser} passwords", { browser: modelData.from })
                tag: move.count(modelData.count)
                chosen: modelData.what === "passwords" && move.forgot
            }
        }
        // How to export them, when nothing was found; the steps in Firefox, when it was.
        Repeater {
            model: !page.found ? [
                ["Chrome", Words.tr("Bookmarks: ⋮ › Bookmarks and lists › Bookmark manager › ⋮ › Export bookmarks. Passwords: ⋮ › Passwords and autofill › Google Password Manager › Settings › Export passwords.")],  // words: a browser's name
                ["Edge", Words.tr("Favorites: ⋯ › Favorites › ⋯ › Export favorites. Passwords: Settings › Passwords (or Wallet) › ⋯ › Export passwords.")],  // words: a browser's name
                ["Safari", Words.tr("File › Export › Bookmarks…, and File › Export › Passwords… (on an older Mac, the passwords are exported from Keychain Access, one at a time).")],  // words: a browser's name
                ["Firefox", Words.tr("Nothing to export: sign in to your Mozilla account in Firefox there and here, and everything comes across.")]  // words: a browser's name
            ] : [
                [Words.tr("Bookmarks"), page.marks.length ? Words.tr("In Firefox press Ctrl+Shift+O, then Import and Backup › Import Bookmarks from HTML…, and choose “{file}” in Downloads.", { file: page.markName }) : Words.tr("None were found.")],
                [Words.tr("Passwords"), page.words.length ? Words.tr("On the Passwords page Firefox opens, press ⋯ › Import from a File…, then Ctrl+L, Ctrl+V (where the file is, copied for you) and Enter.") : Words.tr("None were found: export them on the old computer to bring them too.")]
            ]
            delegate: Row {
                required property var modelData
                width: parent.width
                spacing: Style.stepGroup
                // Wide enough for "Lesezeichen" and "Marque-pages"; a longer word wraps under itself.
                Label {
                    width: Style.space(96)
                    text: parent.modelData[0]
                    wrapMode: Text.WordWrap
                    elide: Text.ElideNone
                    font.pixelSize: Style.body
                    verticalAlignment: Text.AlignTop
                }
                Label {
                    width: parent.width - Style.space(96) - Style.stepGroup
                    text: parent.modelData[1]
                    wrapMode: Text.WordWrap
                    elide: Text.ElideNone
                    font.pixelSize: Style.body
                    font.weight: Font.Normal
                    dim: Style.textDim
                    verticalAlignment: Text.AlignTop
                }
            }
        }
        Label {
            visible: move.forgot
            width: parent.width
            text: Words.tr("The passwords file is deleted here and on the old computer’s drive. If you also saved it somewhere else, delete it there and empty the Recycle Bin or the Trash.")
            wrapMode: Text.WordWrap
            elide: Text.ElideNone
            font.pixelSize: Style.body
            font.weight: Font.Normal
            dim: Style.textDim
        }
    }
    readonly property string markName: {
        const p = move.prepared && move.prepared.bookmarks.length ? move.prepared.bookmarks[0] : "";
        return p ? p.split("/").pop().replace(/\.html$/, "") : "Bookmarks from " + (marks.length ? marks[0].from : "your browser");  // words: the file's name in Downloads, as takumi movein browser writes it
    }
}
