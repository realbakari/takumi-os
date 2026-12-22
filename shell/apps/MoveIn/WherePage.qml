// The first question: where the old computer's files can be read from. Three ways, and above them, when a move
// stopped before its end, the way to carry it on.
import QtQuick
import "../Look"
import "../Parts"

Page {
    id: page
    key: "where"
    title: Words.tr("Where is your old computer?")
    detail: Words.tr("Move in copies your files from a Mac or a Windows PC, and helps with your bookmarks, Wi-Fi networks and apps. Nothing on the old computer changes.")
    back: ""
    next: move.way === "resume" ? Words.tr("Carry on") : Words.tr("Continue")
    canGo: move.way !== ""
    reason: move.way === "" ? Words.tr("Choose one to go on") : ""
    onGo: {
        if (move.way === "resume") move.carryOn();
        else move.page = move.way;
    }
    readonly property var ways: [
        { way: "network", icon: "laptop", title: Words.tr("On this network"), detail: Words.tr("It shares its folder with this computer; nothing to install on it") },
        { way: "drive", icon: "drive", title: Words.tr("On a USB drive or disk"), detail: Words.tr("A drive you copied your files to, its own disk in a case, or Windows beside Takumi") },
        { way: "cloud", icon: "folder", title: Words.tr("In a cloud folder"), detail: Words.tr("OneDrive, Google Drive or Dropbox, already set up on this computer") }
    ]
    Keys.onUpPressed: page.stepWay(-1)
    Keys.onDownPressed: page.stepWay(1)
    // The arrow keys move the choice at once: done many times, so nothing animates.
    function stepWay(d) {
        const all = (move.canResume ? ["resume"] : []).concat(ways.map(w => w.way));
        const at = all.indexOf(move.way);
        move.way = all[Math.max(0, Math.min(all.length - 1, at < 0 ? 0 : at + d))];
        form.reveal(move.way === "resume" ? carryOn : choices.itemAt(ways.findIndex(w => w.way === move.way)));
    }

    EntryForm {
        id: form
        spacing: Style.stepTight
        ChoiceRow {
            id: carryOn
            keyboard: true
            visible: move.canResume
            icon: "history"
            title: move.last.place ? Words.tr("Carry on from {place}", { place: move.last.place }) : Words.tr("Carry on from your old computer")
            detail: move.last.status === "full" ? Words.tr("It stopped because this computer was full; nothing copied is lost")
                : Words.tr("Stopped at {percent}%; nothing copied is lost", { percent: Math.round(100 * (move.last.done || 0) / Math.max(1, move.last.total || 1)) })
            chosen: move.way === "resume"
            onClicked: move.way = "resume"
        }
        Item { width: 1; height: Style.stepGroup; visible: move.canResume }
        Repeater {
            id: choices
            model: page.ways
            delegate: ChoiceRow {
                keyboard: true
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
