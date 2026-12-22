// Wi-Fi networks. Neither Windows nor a Mac lets another computer read the networks it saved, so the person
// saves them on the old computer with one line (shown here, with Copy), and this adds them to NetworkManager:
// each joins by itself when it is in reach. A network that came without its password, or a work one, is said
// as such: it is joined from Quick settings when you are near it.
import QtQuick
import "../Look"
import "../Parts"

Page {
    id: page
    key: "wifi"
    title: Words.tr("Wi-Fi networks")
    property string from: move.home.os === "mac" ? "mac" : "windows"
    // Move In's state, for bindings on a ListView: there, a bare "move" is the list's own move Transition.
    readonly property var moveState: move
    readonly property bool none: move.wifiRead && move.nets.length === 0
    readonly property int adding: move.netsToAdd.length
    detail: !move.wifiRead ? Words.tr("Looking for the networks the old computer saved")
        : none ? Words.tr("Neither Windows nor a Mac lets another computer read the networks it saved. Save them on the old computer with this line, then look again.")
        : move.wifiAdded ? Words.tr("They join by themselves when they are in reach.")
        : Words.tr("These are the networks the old computer saved. They join by themselves when they are in reach.")
    next: none ? Words.tr("Look again") : move.wifiAdding ? Words.tr("Adding") : move.wifiAdded || adding === 0 ? Words.tr("Done") : Words.n(adding, "Add {n} network", "Add {n} networks")
    canGo: move.wifiRead && !move.wifiAdding
    onGoBack: move.page = "what"
    onGo: {
        if (none) move.loadWifi();
        else if (move.wifiAdded || adding === 0) move.page = "what";
        else move.addWifi();
    }
    onShown: if (!move.wifiRead) move.loadWifi()

    EntryForm {
        spacing: Style.stepGroup
        visible: page.none
        Row {
            spacing: Style.stepTight
            Repeater {
                model: [{ key: "windows", name: Words.tr("From Windows") }, { key: "mac", name: Words.tr("From a Mac") }]
                delegate: Pressable {
                    keyboard: true
                    required property var modelData
                    width: tabLabel.implicitWidth + Style.space(24)
                    height: Style.space(30)
                    radius: Math.min(height / 2, Style.buttonRadius)
                    selected: page.from === modelData.key
                    accessibleName: modelData.name
                    onClicked: page.from = modelData.key
                    Label {
                        id: tabLabel
                        anchors.centerIn: parent
                        text: modelData.name
                        font.pixelSize: Style.body
                        dim: page.from === modelData.key ? 1 : Style.textDim
                    }
                }
            }
        }
        Label {
            width: parent.width
            text: page.from === "windows"
                ? Words.tr("On the PC, right-click Start and open Terminal (Admin), then paste this and press Enter. Windows writes each network’s password only for an administrator.")
                : Words.tr("On the Mac, open Terminal, paste this and press Enter. The Mac asks for its password once for each network; Always Allow saves asking again.")
            wrapMode: Text.WordWrap
            elide: Text.ElideNone
            font.pixelSize: Style.body
            font.weight: Font.Normal
            dim: Style.textDim
        }
        CodeLine { line: page.from === "windows" ? (move.wifiHelp ? move.wifiHelp.windows : "") : (move.wifiHelp ? move.wifiHelp.mac : "") }
        Label {
            width: parent.width
            text: Words.tr("It saves them on the old computer’s Desktop. If its files came on a drive, copy that onto the drive too.")
            wrapMode: Text.WordWrap
            elide: Text.ElideNone
            font.pixelSize: Style.caption
            font.weight: Font.Normal
            dim: Style.textFaint
        }
    }
    ListView {
        id: list
        Follow { view: list }
        Fades { view: list }
        visible: !page.none
        width: parent.width
        height: Math.min(contentHeight, parent.height)
        clip: true
        spacing: Style.stepHair
        model: page.moveState.nets
        boundsBehavior: Flickable.StopAtBounds
        delegate: ChoiceRow {
            keyboard: true
            required property var modelData
            readonly property string result: move.wifiResults[modelData.name] ?? ""
            width: ListView.view.width
            compact: true
            enabled: false
            opacity: 1
            icon: "wifi"
            title: modelData.name
            chosen: result === "added" || result === "saved"
            tagWaits: result === "password" || result === "work"
            tagFails: result === "failed"
            tag: result === "added" ? Words.tr("Added") : result === "saved" ? Words.tr("Here already")
                : result === "password" || (!modelData.key && result === "") ? Words.tr("Join it when you are near: no password came with it")
                : result === "work" || (modelData.security === "enterprise" && result === "") ? Words.tr("A work network: sign in when you are near")
                : result === "failed" ? Words.tr("Could not be added")
                : modelData.saved ? Words.tr("Here already") : modelData.security !== "open" ? Words.tr("Password saved")
                : Words.code !== "" ? Words.tr("No password") : "Open"  // words: an open network; English says Open, others No password
        }
    }
}
