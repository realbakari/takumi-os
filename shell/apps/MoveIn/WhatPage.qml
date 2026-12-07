// What to bring: the folders, each with its size as it is measured, all taken to start with; then what is
// not a folder (bookmarks and passwords, Wi-Fi, apps), each a page of its own, and the wallpaper as a theme.
// The action says how much it brings; beside it, the space here, in amber when it does not fit.
import QtQuick
import "../../Look"
import "../../Parts"

Page {
    id: page
    key: "what"
    title: "What to bring"
    detail: "From " + (move.home.name || "the old computer") + (move.placeLabel !== "" && move.placeLabel !== move.home.name ? " on " + move.placeLabel : "")
        + ". Nothing here is replaced: a file whose name is taken comes as “name (from old computer)”."
    readonly property var size: move.human(move.chosenBytes)
    readonly property bool anything: move.chosen.length > 0 || (move.wallpaper !== "" && move.wantWallpaper)
    next: !anything ? "Bring" : move.measuring ? "Bring them" : "Bring " + size[0] + " " + size[1]
    canGo: anything && move.fits
    reason: !anything ? "Choose something to bring"
        : !move.fits ? "Not enough space here: " + move.humanText(move.free) + " free"
        : move.free > 0 ? move.humanText(move.free) + " free here" : ""
    reasonWaits: anything && !move.fits
    onGoBack: move.page = move.homes.length > 1 ? "whose" : (move.way === "network" || move.way === "drive" || move.way === "cloud") ? move.way : "where"
    onGo: move.bring()

    Column {
        width: parent.width
        spacing: Style.stepHair
        Repeater {
            model: move.folders
            delegate: Check {
                required property var modelData
                readonly property var h: move.human(modelData.bytes)
                title: modelData.label
                detail: "To " + modelData.dest.replace(/^\/home\/[^\/]+/, "~").replace(/^\/Users\/[^\/]+/, "~")
                taken: modelData.on
                measuring: modelData.bytes < 0
                value: h[0]
                unit: h[1]
                onToggled: move.toggle(modelData.what)
            }
        }
        Item { width: 1; height: Style.stepBlock }
        Label { text: "Also"; micro: true; leftPadding: Style.stepGroup }
        Item { width: 1; height: Style.stepTight }
        Check {
            visible: move.wallpaper !== ""
            title: "Your wallpaper, as a theme"
            detail: "Into Pictures, and the Core shows a theme in its colours"
            taken: move.wantWallpaper
            onToggled: move.wantWallpaper = !move.wantWallpaper
            value: ""
            unit: ""
        }
        Choice {
            compact: true
            icon: "globe"
            title: "Bookmarks and passwords"
            tag: {
                const b = move.browserFound.filter(o => o.what === "bookmarks").reduce((s, o) => s + o.count, 0);
                const p = move.browserFound.filter(o => o.what === "passwords").reduce((s, o) => s + o.count, 0);
                if (b + p === 0) return "Export them first";
                return [b ? move.count(b) + " bookmarks" : "", p ? move.count(p) + " passwords" : ""].filter(x => x).join(" · ");
            }
            opens: true
            onClicked: move.page = "browser"
        }
        Choice {
            compact: true
            icon: "wifi"
            title: "Wi-Fi networks"
            tag: move.wifiFound.count > 0 ? move.count(move.wifiFound.count) + (move.wifiFound.count === 1 ? " network" : " networks") : "Save them first"
            opens: true
            onClicked: move.page = "wifi"
        }
        Choice {
            compact: true
            icon: "apps"
            title: "Apps"
            tag: move.appsFound.count > 0 ? move.count(move.appsFound.matched) + " of " + move.count(move.appsFound.count) + " have a match here" : "List them first"
            opens: true
            onClicked: move.page = "apps"
        }
    }
}
