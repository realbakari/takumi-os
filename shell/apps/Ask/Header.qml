// The band at the top of Ask, as tall as the Core and in the surface's colour: the three pages, Ask, Routines and
// Models (Ctrl+1, Ctrl+2 and Ctrl+3), and at the right the assistant it talks to. Changing page jumps: it is done often.
import QtQuick
import "../Look"
import "../Parts"

Item {
    id: header
    property string page: "ask"
    property bool waitingForReply: false
    property string engine: ""
    property string subject: ""
    property int waiting: 0              // routines that wait for you: said beside Routines, in amber
    signal pick(string page)
    readonly property int gap: width < Style.space(260) ? Style.stepHair : Style.stepItem
    Row {
        id: tabs
        anchors { left: parent.left; leftMargin: header.gap; verticalCenter: parent.verticalCenter }
        spacing: header.width < Style.space(500) ? Style.stepHair : Style.stepGroup
        Repeater {
            model: [{ slot: 0, id: "ask", text: Words.tr("Ask") }, { slot: 1, id: "routines", text: Words.tr("Routines") }, { slot: 2, id: "models", text: Words.tr("Models") }]
            delegate: AppAction {
                flat: true
                id: tab
                required property var modelData
                readonly property bool current: header.page === modelData.id
                readonly property int mark: dot.visible ? Style.threadNode + Style.stepSnug : 0
                readonly property int room: Math.max(1, preferences.x - 2 * header.gap - 2 * tabs.spacing)
                width: Math.min(Math.floor(room * [0.24, 0.42, 0.34][modelData.slot]),
                                label.implicitWidth + mark + header.gap * 2)
                height: AskStyle.tab
                radius: Math.min(height / 2, Style.buttonRadius)
                color: current ? "transparent" : pressed ? Theme.tint(Style.fillPressed) : hovered ? Theme.tint(Style.fillHover) : "transparent"
                accessibleName: current ? Words.tr("{page}, shown", { page: modelData.text }) : modelData.text
                Accessible.role: Accessible.PageTab
                onClicked: header.pick(modelData.id)
                // The page you are on: a short accent line under its word, as in every app's tabs (Shared/BarTabs.qml)
                Rectangle {
                    visible: tab.current
                    anchors { top: parent.bottom; left: tabRow.left; right: tabRow.right }
                    height: Style.stepHair; radius: height / 2
                    color: Theme.accent
                }
                Row {
                    id: tabRow
                    anchors.centerIn: parent
                    spacing: Style.stepSnug
                    Label {
                        anchors.verticalCenter: parent.verticalCenter
                        id: label
                        width: Math.max(1, Math.min(implicitWidth, tab.width - tab.mark - Style.stepTight))
                        font.pixelSize: header.width < Style.space(260) ? Style.micro : Style.body
                        text: tab.modelData.text
                        font.weight: tab.current ? Font.DemiBold : Font.Normal
                        opacity: tab.current ? 1 : Style.textDim
                    }
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        id: dot
                        visible: tab.modelData.id === "routines" && header.waiting > 0
                        width: Style.threadNode; height: width; radius: width / 2
                        color: Theme.waiting
                    }
                }
            }
        }
    }
    AppAction {
        id: preferences
        anchors { right: parent.right; rightMargin: header.gap; verticalCenter: parent.verticalCenter }
        readonly property bool named: header.width >= Style.space(500)
        width: AskStyle.tab + (named ? caption.implicitWidth + Style.stepSnug : 0)
        height: AskStyle.tab
        enabled: !header.waitingForReply
        flat: true
        accessibleName: Words.tr("Ask preferences")
        Accessible.description: "Ctrl+,"
        selected: header.page === "preferences"
        onClicked: header.pick(selected ? "ask" : "preferences")
        Icon {
            anchors { left: parent.left; leftMargin: (AskStyle.tab - width) / 2; verticalCenter: parent.verticalCenter }
            name: "toggle"
            size: Style.icon
            color: preferences.selected ? Theme.accent : Theme.foreground
        }
        Label {
            id: caption
            visible: preferences.named
            anchors { left: parent.left; leftMargin: AskStyle.tab; verticalCenter: parent.verticalCenter }
            text: Words.tr("Preferences")
            font.weight: Font.Normal
            font.pixelSize: Style.caption
        }
    }
    Shortcut { sequence: "Ctrl+,"; enabled: preferences.enabled; onActivated: preferences.clicked() }
    Label {
        anchors { left: tabs.right; leftMargin: Style.stepItem; right: preferences.left; rightMargin: Style.stepItem; verticalCenter: parent.verticalCenter }
        visible: width >= Style.space(96)
        horizontalAlignment: header.subject ? Text.AlignHCenter : Text.AlignRight
        micro: !header.subject
        font.weight: Font.Medium
        dim: header.subject ? 1 : Style.textDim
        text: header.subject || header.engine
    }
}
