// Your apps: each app the old computer had, beside what Takumi has for it ("You used Photoshop" over "GIMP"),
// from default/movein/apps.tsv. Get gets one from the Shelf (takumi app get, just for you, no password); the
// action gets every one still to get, one after another. Apps nothing here does are named at the end, not hidden.
import QtQuick
import "../Look"
import "../Parts"

Page {
    id: page
    key: "apps"
    title: Words.tr("Your apps")
    // Move In's state, for bindings on a ListView: there, a bare "move" is the list's own move Transition.
    readonly property var moveState: move
    property string from: move.home.os === "mac" ? "mac" : "windows"
    readonly property bool none: move.appsRead && move.appsHelp !== null
    readonly property int remaining: move.toGet.length
    readonly property bool working: Object.keys(move.getting).some(k => move.getting[k] === "getting" || move.getting[k] === "waiting")
    detail: !move.appsRead ? Words.tr("Reading the apps the old computer had")
        : none ? Words.tr("Takumi reads a list of them. Make it on the old computer with this line, then look again.")
        : Words.tr("Each app you used, and what does the same here. Apps come from Flathub just for you, with no password.")
    next: none ? Words.tr("Look again") : working ? Words.tr("Getting apps") : remaining === 0 ? Words.tr("Done") : Words.n(remaining, "Get {n} app", "Get {n} apps")
    canGo: move.appsRead && !working
    onGoBack: { move.dropWaiting(); move.page = "what"; }
    onGo: {
        if (none) move.loadApps();
        else if (remaining === 0) move.page = "what";
        else move.getAll();
    }
    onShown: if (!move.appsRead) move.loadApps()

    Column {
        width: parent.width
        spacing: Style.stepGroup
        visible: page.none
        Row {
            spacing: Style.stepTight
            Repeater {
                model: [{ key: "windows", name: Words.tr("From Windows") }, { key: "mac", name: Words.tr("From a Mac") }]
                delegate: Pressable {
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
                ? Words.tr("On the PC, right-click Start, open Terminal, paste this and press Enter. It writes apps-for-takumi.txt to the Desktop.")
                : Words.tr("On the Mac, open Terminal, paste this and press Enter. It writes apps-for-takumi.txt to the Desktop. When the Mac’s own disk is here, nothing is needed: its Applications folder is read.")
            wrapMode: Text.WordWrap
            elide: Text.ElideNone
            font.pixelSize: Style.body
            font.weight: Font.Normal
            dim: Style.textDim
        }
        CodeLine { line: move.appsHelp ? (page.from === "windows" ? move.appsHelp.windows : move.appsHelp.mac) : "" }
    }
    ListView {
        id: list
        visible: !page.none
        width: parent.width
        height: Math.min(contentHeight, parent.height - (others.visible ? others.height + Style.stepGroup : 0))
        clip: true
        spacing: Style.stepHair
        model: page.moveState.apps
        topMargin: Style.focusGap + Style.focusWidth      // room for a focused button's ring at the list's ends
        bottomMargin: Style.focusGap + Style.focusWidth
        boundsBehavior: Flickable.StopAtBounds
        delegate: Item {
            id: app
            required property var modelData
            required property int index
            readonly property string got: move.getting[modelData.here] ?? ""
            readonly property bool here: modelData.have || got === "got"
            width: ListView.view.width
            height: Style.space(52)
            Column {
                anchors.left: parent.left
                anchors.leftMargin: Style.stepGroup
                anchors.right: act.left
                anchors.rightMargin: Style.stepGroup
                anchors.verticalCenter: parent.verticalCenter
                spacing: Style.stepHair
                Label {
                    width: parent.width
                    text: Words.tr("You used {app}", { app: app.modelData.used })
                    micro: true
                }
                Label {
                    width: parent.width
                    text: app.modelData.here + (app.modelData.why ? "  ·  " + app.modelData.why : "")
                    font.pixelSize: Style.body
                }
            }
            Item {
                id: act
                anchors.right: parent.right
                anchors.rightMargin: Style.stepTight
                anchors.verticalCenter: parent.verticalCenter
                width: Math.max(getButton.width, stateWord.implicitWidth)
                height: Style.rowHeightCompact
                Button {
                    id: getButton
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    small: true
                    visible: !app.here && app.got === "" && app.modelData.how !== "none"
                    text: app.modelData.how === "palette" ? Words.tr("Set up") : Words.tr("Get")
                    onClicked: app.modelData.how === "palette" ? move.search(app.modelData.what) : move.queue(app.modelData)
                    // Tab into a row at the list's edge brings the row, and the ring round its button, into view.
                    onActiveFocusChanged: if (activeFocus) list.positionViewAtIndex(app.index, ListView.Contain)
                }
                Label {
                    id: stateWord
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    visible: !getButton.visible
                    text: app.got === "failed" ? Words.tr("Could not get it") : app.got === "getting" ? Words.tr("Getting") : app.got === "waiting" ? Words.tr("Next")
                        : app.modelData.how === "ships" ? Words.tr("Here already") : app.here && app.modelData.how !== "none" ? Words.tr("Here") : ""
                    color: app.got === "failed" ? Theme.danger : Theme.withAlpha(Theme.foreground, Style.textDim)
                    font.pixelSize: Style.caption
                }
            }
        }
    }
    Label {
        id: others
        visible: !page.none && move.others.length > 0
        anchors.top: list.bottom
        anchors.topMargin: Style.stepGroup
        width: parent.width
        text: Words.n(move.others.length, "{n} more has nothing like it here: {apps}. Windows ones may run in Windows in a box: type windows in the Palette.",
                "{n} more have nothing like them here: {apps}. Windows ones may run in Windows in a box: type windows in the Palette.",
                { apps: move.others.length > 12 ? Words.tr("{apps}, and {n} more", { apps: move.others.slice(0, 12).join(", "), n: move.others.length - 12 })
                                                 : move.others.join(", ") })
        wrapMode: Text.WordWrap
        elide: Text.ElideNone
        maximumLineCount: 4
        font.pixelSize: Style.caption
        font.weight: Font.Normal
        dim: Style.textFaint
    }
}
