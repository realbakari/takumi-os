// Over the network: the old computer shares its user folder (SMB, which Windows and macOS both have built in),
// and Takumi opens it through gvfs. Three steps on the old computer, then its name, the user name and the
// password here. Macs say they share files, so they are listed; Windows does not, so its name is typed.
import QtQuick
import "../Look"
import "../Parts"

Page {
    id: page
    key: "network"
    title: Words.tr("Share your folder on the old computer")
    detail: ""
    property string from: "windows"       // or "mac": which steps are shown
    readonly property bool busy: move.reaching !== "" || move.looking
    next: busy ? Words.tr("Connecting") : Words.tr("Connect")
    canGo: !busy && computer.text.trim() !== "" && user.text.trim() !== "" && password.text !== ""
    reason: move.reachError !== "" ? move.reachError : (canGo || busy ? "" : Words.tr("Type the computer’s name, your user name and password"))
    reasonWaits: move.reachError !== "" && !move.reachFailed
    reasonFails: move.reachError !== "" && move.reachFailed
    onGoBack: { move.cancel(); move.page = "where"; }
    onGo: move.reach({ kind: "computer", id: computer.text.trim(), host: computer.text.trim(), label: computer.text.trim() }, user.text.trim(), password.text)
    onShown: {
        move.reachError = "";
        Qt.callLater(() => {
            if (!page.current) return;
            if (form.contentHeight > form.height) {
                form.contentY = 0;
                tabs.itemAt(page.from === "windows" ? 0 : 1)?.forceActiveFocus();
            } else computer.take();
        });
    }
    Connections {
        target: page.move
        function onReachWrongChanged() { if (page.current && page.move.reachWrong) password.reject(); }
        function onPageChanged() { if (page.move.page !== "network") password.clear(); }
    }

    EntryForm {
        id: form
        spacing: Style.stepGroup
        // Which old computer: its steps differ.
        Row {
            spacing: Style.stepTight
            Repeater {
                id: tabs
                model: [{ key: "windows", name: Words.tr("From Windows") }, { key: "mac", name: Words.tr("From a Mac") }]
                delegate: AppAction {
                    flat: !selected
                    required property var modelData
                    width: tabLabel.implicitWidth + Style.space(24)
                    height: Style.space(30)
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
        Repeater {
            model: page.from === "windows" ? [
                Words.tr("On the PC, open File Explorer and go to {folder}. Right-click your folder, choose Properties, then the Sharing tab, Share…, and Share. If Windows asks, turn on file sharing for private networks.", { folder: "C:\\Users" }),
                Words.tr("Its name is in Settings › System › About, as Device name."),
                Words.tr("Below, sign in as you do on the PC: your user name, or the email of your Microsoft account with its password (not the PIN).")
            ] : [
                Words.tr("On the Mac, open System Settings › General › Sharing and turn on File Sharing."),
                Words.tr("Press ⓘ beside it, then Options…, and turn on your account under Windows File Sharing."),
                Words.tr("Its name is shown there under File Sharing, and Macs that share are listed below. Sign in with the Mac’s user name and password.")
            ]
            delegate: Row {
                required property string modelData
                required property int index
                width: parent.width
                spacing: Style.stepGroup
                Label {
                    width: Style.stepBlock
                    text: String(parent.index + 1)
                    font.family: Style.monoFamily
                    font.pixelSize: Style.body
                    dim: Style.textDim
                    verticalAlignment: Text.AlignTop
                }
                Label {
                    width: parent.width - Style.stepBlock - Style.stepGroup
                    text: parent.modelData
                    wrapMode: Text.WordWrap
                    elide: Text.ElideNone
                    font.pixelSize: Style.body
                    font.weight: Font.Normal
                    dim: Style.textDim
                    verticalAlignment: Text.AlignTop
                }
            }
        }
        // Found on the network, or open already: a press fills in the name, or goes on with the open one.
        Column {
            width: parent.width
            visible: page.move.nearby.length + page.move.shares.length > 0
            Repeater {
                model: page.move.shares.concat(page.move.nearby).slice(0, 3)
                delegate: ChoiceRow {
                    keyboard: true
                    required property var modelData
                    compact: true
                    icon: "laptop"
                    title: modelData.label
                    tag: modelData.state !== "open" ? Words.tr("Use this") : Words.code !== "" ? Words.tr("Already open") : "Open"  // words: English says Open; others say Already open
                    enabled: !page.busy
                    chosen: modelData.state !== "open" && computer.text === modelData.host
                    onClicked: {
                        if (modelData.state === "open") move.reach(modelData, "", "");
                        else { computer.text = modelData.host; user.take(); }
                    }
                }
            }
        }
        TypeBox { id: computer; width: parent.width; onTextChanged: password.clear(); label: Words.tr("The computer’s name"); hint: page.from === "windows" ? "DESKTOP-4KQ2" : "Miras-MacBook.local" }
        Grid {
            id: account
            readonly property real cell: columns === 2 ? (width - columnSpacing) / 2 : width
            width: parent.width
            columns: width >= Style.space(520) ? 2 : 1
            columnSpacing: Style.stepItem
            rowSpacing: Style.stepGroup
            TypeBox { id: user; width: account.cell; onTextChanged: password.clear(); label: Words.tr("Your user name on it") }
            TypeBox { id: password; width: account.cell; label: Words.tr("Its password"); secret: true; onCorrected: page.move.reachError = "" }
        }
    }
}
