// The last question: which disk. Each says what is on it now; the one chosen says what erasing it takes
// away. Erasing asks twice: the button turns red and waits five seconds for the second press.
import QtQuick
import "../Look"
import "Disk.js" as Disk
import "../Parts"

Page {
    id: page
    key: "disk"
    title: Words.tr("Where should Takumi go?")
    detail: !chosen ? Words.tr("Choose a disk to continue.")
          : beside ? Words.tr("Windows stays on this disk.")
          : page.setup.disks.filter(d => d.ok).length > 1 ? Words.tr("Choose a disk. Takumi takes all of it.")
          : Words.tr("Takumi takes all of this disk.")
    property string confirmed: ""
    readonly property string selection: Disk.confirmation(chosen, page.setup.mode)
    readonly property bool armed: confirmed !== "" && confirmed === selection
    onSelectionChanged: confirmed = ""
    readonly property var chosen: page.setup.diskInfo
    readonly property var facts: page.setup.facts
    readonly property bool flat: (facts.battery ?? -1) >= 0 && facts.plugged === false && facts.battery < 20
    readonly property bool beside: page.setup.mode === "beside"
    next: beside ? (armed ? Words.tr("Press again to install") : Words.tr("Install beside Windows")) : (armed ? Words.tr("Press again to erase it") : Words.tr("Erase and install"))
    warn: armed && !beside
    canGo: selection !== "" && !flat
    onCanGoChanged: if (!canGo) confirmed = ""
    signal install()
    onGo: {
        if (!canGo) return;
        if (!armed) { confirmed = selection; disarm.restart(); return; }
        confirmed = ""; disarm.stop(); page.install();
    }
    onCurrentChanged: confirmed = ""
    Timer { id: disarm; interval: 5000; onTriggered: page.confirmed = "" }
    Keys.onUpPressed: page.step(-1)
    Keys.onDownPressed: page.step(1)
    function step(by) {
        const ok = page.setup.disks.filter(d => d.ok);
        const i = ok.findIndex(d => d.path === page.setup.disk);
        if (ok.length) { page.setup.pickDisk(ok[Math.max(0, Math.min(ok.length - 1, i + by))].path); confirmed = ""; }
    }
    function holds(d) {
        return { Windows: Words.tr("Windows is on it"), macOS: Words.tr("macOS is on it"), Linux: Words.tr("Linux is on it"), Takumi: Words.tr("Takumi is on it"),
                 files: Words.tr("Files are on it"), nothing: Words.tr("Empty") }[d.holds] ?? "";
    }

    Column {
        width: parent.width
        spacing: Style.space(6)
        Repeater {
            model: page.setup.disks
            // The size at the row's end in tabular figures, so a long disk name never cuts it short.
            delegate: ChoiceRow {
                required property var modelData
                keyboard: true
                icon: modelData.kind === "usb" ? "usb" : "drive"
                title: modelData.name
                tag: Words.sizeSaid(modelData.sizeText)
                detail: modelData.ok ? page.holds(modelData) : Words.tr(modelData.why)
                enabled: modelData.ok
                chosen: modelData.path === page.setup.disk
                onClicked: { page.setup.pickDisk(modelData.path); page.confirmed = ""; }
            }
        }
    }
    Label {
        width: parent.width
        visible: page.setup.disksRead && page.setup.disks.length === 0
        wrapMode: Text.WordWrap; elide: Text.ElideNone
        text: Words.tr("No disk to put Takumi on. Connect one, and it shows here.")
        dim: Style.textDim
    }
    // Windows with room beside it: keep it, or erase the whole disk.
    Column {
        width: parent.width
        spacing: Style.space(4)
        visible: !!page.chosen && page.chosen.beside
        ChoiceRow {
            beside: true; keyboard: true
            width: parent.width
            title: Words.tr("Beside Windows")
            detail: Words.tr("Uses the {size} of free space; Windows stays", { size: page.chosen && page.chosen.freeText ? Words.sizeSaid(page.chosen.freeText) : "" })
            chosen: page.beside
            onClicked: { page.setup.mode = "beside"; page.confirmed = ""; }
        }
        ChoiceRow {
            beside: true; keyboard: true
            width: parent.width
            title: Words.tr("Erase the whole disk")
            detail: Words.tr("Windows and every file on the disk go")
            chosen: !page.beside
            onClicked: { page.setup.mode = "erase"; page.confirmed = ""; }
        }
    }
    Label {
        width: parent.width
        visible: !!page.chosen && page.chosen.holds === "Windows" && !page.chosen.beside && page.chosen.ok
        wrapMode: Text.WordWrap; elide: Text.ElideNone
        text: Words.tr("To keep Windows, make room in it first: in Windows, open Disk Management, right-click the C: drive and choose Shrink Volume, 40 GB or more. Then start this disc again.")
        dim: Style.textDim
        font.pixelSize: Style.body
    }
    Label {
        width: parent.width
        visible: page.beside
        wrapMode: Text.WordWrap; elide: Text.ElideNone
        text: Words.tr("Windows stays as it is. When the computer starts, a menu offers Takumi and Windows for three seconds.")
        dim: Style.textDim
        font.pixelSize: Style.body
        font.weight: Font.Normal
    }
    // Something to have ready before going on: amber, what waits on the person.
    Label {
        width: parent.width
        visible: page.beside && !!page.chosen && !!page.chosen.bitlocker
        wrapMode: Text.WordWrap; elide: Text.ElideNone
        text: Words.tr("Windows will ask once for its BitLocker recovery key afterwards: have it ready (aka.ms/myrecoverykey).")
        color: Theme.waitingText
        font.pixelSize: Style.body
    }
    // A disk on a cable: the computer starts from it, so it waits on the person to stay plugged in (amber).
    Label {
        width: parent.width
        visible: !!page.chosen && page.chosen.kind === "usb"
        wrapMode: Text.WordWrap; elide: Text.ElideNone
        text: Words.tr("Keep this disk plugged in: the computer starts Takumi from it.")
        color: Theme.waitingText
        font.pixelSize: Style.body
    }
    Label {
        width: parent.width
        visible: !!page.chosen && !page.beside
        wrapMode: Text.WordWrap; elide: Text.ElideNone
        readonly property string os: page.chosen ? page.chosen.holds : ""
        text: os === "nothing" ? Words.tr("It is empty.")
            : ["Windows", "macOS", "Linux", "Takumi"].indexOf(os) >= 0 ? Words.tr("Everything on it will be erased: {system} and every file with it.", { system: os })
            : Words.tr("Everything on it will be erased.")
        color: os === "nothing" ? Theme.withAlpha(Theme.foreground, Style.textDim) : Theme.dangerText
        font.pixelSize: Style.body
    }
    Label {
        width: parent.width
        visible: (page.facts.battery ?? -1) >= 0 && page.facts.plugged === false && page.facts.battery < 50
        wrapMode: Text.WordWrap; elide: Text.ElideNone
        text: page.flat ? Words.tr("Plug in the charger to go on: the battery is at {percent}%, too low to finish.", { percent: page.facts.battery })
            : Words.tr("Plug in the charger if you can: installing takes a while, and the battery is at {percent}%.", { percent: page.facts.battery })
        // The charger waits on the person (amber); nothing has failed.
        color: page.flat ? Theme.waitingText : Theme.withAlpha(Theme.foreground, Style.textDim)
        font.pixelSize: Style.body
    }
}
