// Your apps: each app the old computer had, beside what Takumi has for it ("You used Photoshop" over "GIMP"),
// from default/movein/apps.tsv. Get gets one from the Shelf (takumi app get, just for you, no password); the
// action gets every one still to get, one after another. Apps nothing here does are named at the end, not hidden.
import QtQuick
import "../../Look"
import "../../Parts"

Page {
    id: page
    key: "apps"
    title: "Your apps"
    property string from: move.home.os === "mac" ? "mac" : "windows"
    readonly property bool none: move.appsRead && move.appsHelp !== null
    readonly property int remaining: move.toGet.length
    readonly property bool working: Object.keys(move.getting).some(k => move.getting[k] === "getting" || move.getting[k] === "waiting")
    detail: !move.appsRead ? "Reading the apps the old computer had"
        : none ? "Takumi reads a list of them. Make it on the old computer with this line, then look again."
        : "Each app you used, and what does the same here. Apps come from Flathub just for you, with no password."
    next: none ? "Look again" : working ? "Getting apps" : remaining === 0 ? "Done" : remaining === 1 ? "Get 1 app" : "Get " + remaining + " apps"
    canGo: move.appsRead && !working
    onGoBack: move.page = "what"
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
                model: [{ key: "windows", name: "From Windows" }, { key: "mac", name: "From a Mac" }]
                delegate: Pressable {
                    required property var modelData
                    width: tabLabel.implicitWidth + Style.space(24)
                    height: Style.space(30)
                    radius: height / 2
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
                ? "On the PC, right-click Start, open Terminal, paste this and press Enter. It writes apps-for-takumi.txt to the Desktop."
                : "On the Mac, open Terminal, paste this and press Enter. It writes apps-for-takumi.txt to the Desktop. When the Mac's own disk is here, nothing is needed: its Applications folder is read."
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
        model: move.apps
        boundsBehavior: Flickable.StopAtBounds
        delegate: Item {
            id: app
            required property var modelData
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
                    text: "You used " + app.modelData.used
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
                    text: app.modelData.how === "palette" ? "Set up" : "Get"
                    onClicked: app.modelData.how === "palette" ? move.search(app.modelData.what) : move.queue(app.modelData)
                }
                Label {
                    id: stateWord
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    visible: !getButton.visible
                    text: app.got === "failed" ? "Could not get it" : app.got === "getting" ? "Getting" : app.got === "waiting" ? "Next"
                        : app.modelData.how === "ships" ? "Here already" : app.here && app.modelData.how !== "none" ? "Here" : ""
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
        text: (move.others.length === 1 ? "1 more has nothing like it here: " : move.others.length + " more have nothing like them here: ") + move.others.slice(0, 12).join(", ")
            + (move.others.length > 12 ? ", and " + (move.others.length - 12) + " more" : "") + ". Windows ones may run in Windows in a box: type windows in the Palette."
        wrapMode: Text.WordWrap
        elide: Text.ElideNone
        maximumLineCount: 4
        font.pixelSize: Style.caption
        font.weight: Font.Normal
        dim: Style.textFaint
    }
}
