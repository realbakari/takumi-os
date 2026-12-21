// A drive: one the old computer's files were copied to, its own disk in a USB case, or Windows on this
// computer's disk. The list follows what is plugged in. A locked one (BitLocker, LUKS) asks for its password
// here; a Mac's own disk (APFS) cannot be read, and its row says so.
import QtQuick
import "../Look"
import "../Parts"

Page {
    id: page
    key: "drive"
    title: Words.tr("Plug in the drive")
    detail: Words.tr("A drive you copied your files to, or the old computer's own disk in a USB case. A Mac's own disk cannot be read here: share its folder over the network instead.")
    property string picked: ""
    readonly property var drive: move.drives.find(d => d.id === picked) ?? null
    readonly property bool locked: drive !== null && drive.state === "locked"
    onLockedChanged: if (!locked) password.clear()
    onPickedChanged: password.clear()
    readonly property bool busy: move.reaching !== "" || move.looking
    next: busy ? Words.tr("Opening") : locked ? Words.tr("Unlock") : Words.tr("Open")
    canGo: !busy && drive !== null && drive.why === "" && (!locked || password.text !== "")
    reason: move.reachError !== "" ? move.reachError
        : drive === null ? (move.drives.length ? Words.tr("Choose the drive") : Words.tr("Plug in a drive to go on"))
        : drive.why !== "" ? Words.tr("This drive cannot be read here")
        : locked && password.text === "" ? Words.tr("Type its password") : ""
    reasonWaits: move.reachError !== "" && !move.reachFailed
    reasonFails: move.reachError !== "" && move.reachFailed
    onGoBack: { move.reachError = ""; move.page = "where"; }
    onGo: move.reach(drive, "", locked ? password.text : "")
    onShown: { move.reachError = ""; picked = move.drives.length === 1 ? move.drives[0].id : picked; }
    Connections {
        target: page.move
        function onReachWrongChanged() { if (page.current && page.move.reachWrong) password.reject(); }
        function onPageChanged() { if (page.move.page !== "drive") password.clear(); }
    }

    EntryForm {
        spacing: Style.stepTight
        Label {
            visible: move.placesRead && move.drives.length === 0
            width: parent.width
            text: Words.tr("No drive is plugged in. It shows here as soon as it is.")
            dim: Style.textFaint
            font.pixelSize: Style.body
            font.weight: Font.Normal
        }
        Repeater {
            model: move.drives
            delegate: ChoiceRow {
                keyboard: true
                required property var modelData
                icon: modelData.state === "locked" ? "lock" : "drive"
                title: modelData.label
                detail: modelData.why !== "" ? Words.tr("Cannot be read: {why}", { why: modelData.why }) : modelData.detail
                // "Open" here is a state, not the verb on the button: another language says it apart.
                tag: modelData.state !== "open" ? "" : Words.code !== "" ? Words.tr("Already open") : "Open"  // words: English says Open; others say Already open
                chosen: page.picked === modelData.id
                enabled: !page.busy && modelData.why === ""
                onClicked: { page.picked = modelData.id; move.reachError = ""; if (modelData.state === "locked") password.input.forceActiveFocus(); }
            }
        }
        Item { width: 1; height: Style.stepItem; visible: page.locked }
        Field { id: password; visible: page.locked; hint: Words.tr("The drive's password or recovery key"); secret: true; onCorrected: page.move.reachError = "" }
    }
}
