// What to bring: the folders, each with its size as it is measured, all taken to start with; then what is
// not a folder (bookmarks and passwords, Wi-Fi, apps), each a page of its own, and the wallpaper as a theme.
// The action says how much it brings; beside it, the space here, in amber when it does not fit.
import QtQuick
import "../Look"
import "../Parts"

Page {
    id: page
    key: "what"
    title: Words.tr("What to bring")
    detail: !move.home.name ? Words.tr("From the old computer. Nothing here is replaced: a file whose name is taken comes as “name (from old computer)”.")
        : move.placeLabel !== "" && move.placeLabel !== move.home.name
        ? Words.tr("From {name} on {place}. Nothing here is replaced: a file whose name is taken comes as “name (from old computer)”.", { name: move.home.name, place: move.placeLabel })
        : Words.tr("From {name}. Nothing here is replaced: a file whose name is taken comes as “name (from old computer)”.", { name: move.home.name })
    readonly property var size: move.human(move.chosenBytes)
    readonly property bool anything: move.chosen.length > 0 || (move.wallpaper !== "" && move.wantWallpaper)
    next: !anything ? Words.tr("Bring") : move.measuring ? Words.tr("Bring them") : Words.tr("Bring {size}", { size: size[0] + " " + size[1] })
    canGo: anything && move.fits
    reason: !anything ? Words.tr("Choose something to bring")
        : !move.fits ? Words.tr("Not enough space here: {size} free", { size: move.humanText(move.free) })
        : move.free > 0 ? Words.tr("{size} free here", { size: move.humanText(move.free) }) : ""
    reasonWaits: anything && !move.fits
    onGoBack: { move.cancel(); move.page = move.homes.length > 1 ? "whose" : (move.way === "network" || move.way === "drive" || move.way === "cloud") ? move.way : "where"; }
    onGo: move.bring()

    // Scrolls when the window is short, keeping the focused row in view and the foot's actions clear of it.
    EntryForm {
        spacing: Style.stepHair
        Repeater {
            model: move.folders
            delegate: Check {
                required property var modelData
                readonly property var h: move.human(modelData.bytes)
                title: modelData.label
                detail: Words.tr("To {folder}", { folder: move.tilde(modelData.dest) })
                taken: modelData.on
                measuring: modelData.bytes < 0
                value: h[0]
                unit: h[1]
                onToggled: move.toggle(modelData.what)
            }
        }
        Item { width: 1; height: Style.stepBlock }
        Label { text: Words.tr("Also"); micro: true; leftPadding: Style.stepGroup }
        Item { width: 1; height: Style.stepTight }
        Check {
            visible: move.wallpaper !== ""
            title: Words.tr("Your wallpaper, as a theme")
            detail: Words.tr("Into Pictures, and the Core shows a theme in its colours")
            taken: move.wantWallpaper
            onToggled: move.wantWallpaper = !move.wantWallpaper
            value: ""
            unit: ""
        }
        ChoiceRow {
            keyboard: true
            compact: true
            icon: "globe"
            title: Words.tr("Bookmarks and passwords")
            tag: {
                const b = move.browserFound.filter(o => o.what === "bookmarks").reduce((s, o) => s + o.count, 0);
                const p = move.browserFound.filter(o => o.what === "passwords").reduce((s, o) => s + o.count, 0);
                if (b + p === 0) return Words.tr("Export them first");
                return [b ? Words.n(b, "{n} bookmark", "{n} bookmarks", { n: move.count(b) }) : "", p ? Words.n(p, "{n} password", "{n} passwords", { n: move.count(p) }) : ""].filter(x => x).join(" · ");
            }
            opens: true
            onClicked: move.page = "browser"
        }
        ChoiceRow {
            keyboard: true
            compact: true
            icon: "wifi"
            title: Words.tr("Wi-Fi networks")
            tag: move.wifiFound.count > 0 ? Words.n(move.wifiFound.count, "{n} network", "{n} networks", { n: move.count(move.wifiFound.count) }) : Words.tr("Save them first")
            opens: true
            onClicked: move.page = "wifi"
        }
        ChoiceRow {
            keyboard: true
            compact: true
            icon: "apps"
            title: Words.tr("Apps")
            tag: move.appsFound.count > 0 ? Words.tr("{matched} of {n} have a match here", { matched: move.count(move.appsFound.matched), n: move.count(move.appsFound.count) }) : Words.tr("List them first")
            opens: true
            onClicked: move.page = "apps"
        }
    }
}
