// The first question: where the old computer's files can be read from. Three ways, and above them, when a move
// stopped before its end, the way to carry it on.
import QtQuick
import "../../Look"
import "../../Parts"

Page {
    id: page
    key: "where"
    title: "Where is your old computer?"
    detail: "Move in copies your files from a Mac or a Windows PC, and helps with your bookmarks, Wi-Fi networks and apps. Nothing on the old computer changes."
    back: ""
    next: move.way === "resume" ? "Carry on" : "Continue"
    canGo: move.way !== ""
    reason: move.way === "" ? "Choose one to go on" : ""
    onGo: {
        if (move.way === "resume") move.carryOn();
        else move.page = move.way;
    }
    readonly property var ways: [
        { way: "network", icon: "laptop", title: "On this network", detail: "It shares its folder with this computer; nothing to install on it" },
        { way: "drive", icon: "drive", title: "On a USB drive or disk", detail: "A drive you copied your files to, its own disk in a case, or Windows beside Takumi" },
        { way: "cloud", icon: "folder", title: "In a cloud folder", detail: "OneDrive, Google Drive or Dropbox, already set up on this computer" }
    ]
    Keys.onUpPressed: page.stepWay(-1)
    Keys.onDownPressed: page.stepWay(1)
    // The arrow keys move the choice at once: done many times, so nothing animates.
    function stepWay(d) {
        const all = (move.canResume ? ["resume"] : []).concat(ways.map(w => w.way));
        const at = all.indexOf(move.way);
        move.way = all[Math.max(0, Math.min(all.length - 1, at < 0 ? 0 : at + d))];
    }

    Column {
        width: parent.width
        spacing: Style.stepTight
        Choice {
            visible: move.canResume
            icon: "history"
            title: "Carry on from " + (move.last.place || "your old computer")
            detail: move.last.status === "full" ? "It stopped because this computer was full; nothing copied is lost"
                : "Stopped at " + Math.round(100 * (move.last.done || 0) / Math.max(1, move.last.total || 1)) + "%; nothing copied is lost"
            chosen: move.way === "resume"
            onClicked: move.way = "resume"
        }
        Item { width: 1; height: Style.stepGroup; visible: move.canResume }
        Repeater {
            model: page.ways
            delegate: Choice {
                required property var modelData
                icon: modelData.icon
                title: modelData.title
                detail: modelData.detail
                chosen: move.way === modelData.way
                onClicked: move.way = modelData.way
            }
        }
    }
}
