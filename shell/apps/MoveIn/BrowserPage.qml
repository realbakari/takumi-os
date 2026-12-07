// Bookmarks and passwords, into Firefox. Firefox takes them only from its own windows, so Move in gets the
// files ready (Chrome's, Edge's and Brave's bookmarks read straight from the old disk; the exports a person made
// on the old computer), opens Firefox, and says the two steps there. The passwords file holds every password in
// plain text: it is kept in memory only, and deleted, here and on the old computer, once Firefox has them.
import QtQuick
import "../../Look"
import "../../Parts"

Page {
    id: page
    key: "browser"
    title: "Bookmarks and passwords"
    readonly property var marks: move.browserFound.filter(o => o.what === "bookmarks")
    readonly property var words: move.browserFound.filter(o => o.what === "passwords")
    readonly property bool found: marks.length + words.length > 0
    readonly property bool opened: move.prepared !== null
    detail: !found ? "Neither Windows nor a Mac lets another computer read saved passwords, and Safari keeps its bookmarks its own way. Export them on the old computer, to its Desktop, then look again."
        : "Firefox, which Takumi comes with, takes them from its own windows. Open it, follow the steps, and come back."
    next: !found ? "Look again" : !opened ? "Open Firefox" : words.length && !move.forgot ? "Delete the passwords file" : "Done"
    reason: found && opened && words.length && !move.forgot ? "It holds every password in plain text" : ""
    reasonWaits: found && opened && words.length > 0 && !move.forgot
    other: found && opened ? "Open Firefox again" : ""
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
            delegate: Choice {
                required property var modelData
                compact: true
                enabled: false
                opacity: 1
                icon: modelData.what === "bookmarks" ? "globe" : "key"
                title: modelData.from + (modelData.what === "bookmarks" ? " bookmarks" : " passwords")
                tag: move.count(modelData.count)
                chosen: modelData.what === "passwords" && move.forgot
            }
        }
        // How to export them, when nothing was found; the steps in Firefox, when it was.
        Repeater {
            model: !page.found ? [
                ["Chrome", "Bookmarks: ⋮ › Bookmarks and lists › Bookmark manager › ⋮ › Export bookmarks. Passwords: ⋮ › Passwords and autofill › Google Password Manager › Settings › Export passwords."],
                ["Edge", "Favorites: ⋯ › Favorites › ⋯ › Export favorites. Passwords: Settings › Passwords (or Wallet) › ⋯ › Export passwords."],
                ["Safari", "File › Export › Bookmarks…, and File › Export › Passwords… (on an older Mac, the passwords are exported from Keychain Access, one at a time)."],
                ["Firefox", "Nothing to export: sign in to your Mozilla account in Firefox there and here, and everything comes across."]
            ] : [
                ["Bookmarks", page.marks.length ? "In Firefox press Ctrl+Shift+O, then Import and Backup › Import Bookmarks from HTML…, and choose “" + page.markName + "” in Downloads." : "None were found."],
                ["Passwords", page.words.length ? "On the Passwords page Firefox opens, press ⋯ › Import from a File…, then Ctrl+L, Ctrl+V (where the file is, copied for you) and Enter." : "None were found: export them on the old computer to bring them too."]
            ]
            delegate: Row {
                required property var modelData
                width: parent.width
                spacing: Style.stepGroup
                Label {
                    width: Style.space(80)
                    text: parent.modelData[0]
                    font.pixelSize: Style.body
                    verticalAlignment: Text.AlignTop
                }
                Label {
                    width: parent.width - Style.space(80) - Style.stepGroup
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
            text: "The passwords file is deleted here and on the old computer's drive. If you also saved it somewhere else, delete it there and empty the Recycle Bin or the Trash."
            wrapMode: Text.WordWrap
            elide: Text.ElideNone
            font.pixelSize: Style.body
            font.weight: Font.Normal
            dim: Style.textDim
        }
    }
    readonly property string markName: {
        const p = move.prepared && move.prepared.bookmarks.length ? move.prepared.bookmarks[0] : "";
        return p ? p.split("/").pop().replace(/\.html$/, "") : "Bookmarks from " + (marks.length ? marks[0].from : "your browser");
    }
}
