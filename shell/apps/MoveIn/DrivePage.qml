// A drive: one the old computer's files were copied to, its own disk in a USB case, or Windows on this
// computer's disk. The list follows what is plugged in. A locked one (BitLocker, LUKS) asks for its password
// here; a Mac's own disk (APFS) cannot be read, and its row says so.
import QtQuick
import "../../Look"
import "../../Parts"

Page {
    id: page
    key: "drive"
    title: "Plug in the drive"
    detail: "A drive you copied your files to, or the old computer's own disk in a USB case. A Mac's own disk cannot be read here: share its folder over the network instead."
    property string picked: ""
    readonly property var drive: move.drives.find(d => d.id === picked) ?? null
    readonly property bool locked: drive !== null && drive.state === "locked"
    readonly property bool busy: move.reaching !== "" || move.looking
    next: busy ? "Opening" : locked ? "Unlock" : "Open"
    canGo: !busy && drive !== null && drive.why === "" && (!locked || password.text !== "")
    reason: move.reachError !== "" ? move.reachError
        : drive === null ? (move.drives.length ? "Choose the drive" : "Plug in a drive to go on")
        : drive.why !== "" ? "This drive cannot be read here"
        : locked && password.text === "" ? "Type its password" : ""
    reasonWaits: move.reachError !== "" && !move.reachFailed
    reasonFails: move.reachError !== "" && move.reachFailed
    onGoBack: { move.reachError = ""; move.page = "where"; }
    onGo: move.reach(drive, "", locked ? password.text : "")
    onShown: { move.reachError = ""; picked = move.drives.length === 1 ? move.drives[0].id : picked; }
    Connections {
        target: page.move
        function onReachWrongChanged() { if (page.move.reachWrong) { password.wrong = true; password.clear(); password.input.forceActiveFocus(); } }
        function onPageChanged() { if (page.move.page !== "drive") password.clear(); }
    }

    Column {
        width: parent.width
        spacing: Style.stepTight
        Label {
            visible: move.placesRead && move.drives.length === 0
            width: parent.width
            text: "No drive is plugged in. It shows here as soon as it is."
            dim: Style.textFaint
            font.pixelSize: Style.body
            font.weight: Font.Normal
        }
        Repeater {
            model: move.drives
            delegate: Choice {
                required property var modelData
                icon: modelData.state === "locked" ? "lock" : "drive"
                title: modelData.label
                detail: modelData.why !== "" ? "Cannot be read: " + modelData.why : modelData.detail
                tag: modelData.state === "open" ? "Open" : ""
                chosen: page.picked === modelData.id
                enabled: modelData.why === ""
                onClicked: { page.picked = modelData.id; move.reachError = ""; if (modelData.state === "locked") password.input.forceActiveFocus(); }
            }
        }
        Item { width: 1; height: Style.stepItem; visible: page.locked }
        Field { id: password; visible: page.locked; hint: "The drive's password or recovery key"; secret: true }
    }
}
