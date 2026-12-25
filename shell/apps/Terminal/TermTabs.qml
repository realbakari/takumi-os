// The window's tabs in its bar: each a word (what runs in it, else its folder) after a dot that reads its state:
// the accent while a command runs, amber when something in it asked for you (a bell, a notice: an agent waiting),
// red when its last command failed, nothing when it rests. One Tab stop; Left and Right walk them; the ring is
// round the tab in front. A tab pointed at offers its ×. The words get shorter as the room does (room, the bar's);
// at their shortest the row goes on past it, and TermBar scrolls it.
import QtQuick
import "../Look"
import "../Parts"

Row {
    id: bar
    property var tabs: []           // the holders (TerminalPage.tabs)
    property Item front: null
    property bool compact: false
    property real room: Infinity
    // A tab's words at most: what the room leaves each, once its dot, its × and the gap beside it have theirs.
    readonly property int most: Math.max(Sizes.tabLeast, Math.min(Sizes.tabMax,
        Math.floor((room + spacing) / Math.max(1, tabs.length) - spacing - Style.stepSnug * 3 - Style.stepGroup)))
    readonly property Item frontTab: { for (let i = 0; i < each.count; i++) { const t = each.itemAt(i); if (t && t.isFront) return t; } return null; }
    signal chosen(Item tab)
    signal closing(Item tab)
    spacing: compact ? Style.stepGroup : Style.stepBlock
    activeFocusOnTab: true
    Accessible.role: Accessible.PageTabList
    function step(by) {
        if (tabs.length < 2) return;
        chosen(tabs[(tabs.indexOf(front) + by + tabs.length) % tabs.length]);
    }
    Keys.onLeftPressed: step(-1)
    Keys.onRightPressed: step(1)

    Repeater {
        id: each
        model: bar.tabs
        delegate: Item {
            id: tab
            required property Item modelData
            readonly property bool isFront: bar.front === modelData
            readonly property Item pane: modelData.current
            readonly property string mood: !pane ? "" : modelData.waiting ? "waiting" : pane.session.busy ? "running" : pane.lastFailed ? "failed" : ""
            width: row.implicitWidth
            height: Style.barHeight
            Accessible.role: Accessible.PageTab
            Accessible.name: (pane ? pane.label : "") + (tab.mood === "waiting" ? ", " + Words.tr("waiting for you") : tab.mood === "failed" ? ", " + Words.tr("last command failed") : "")
            Accessible.selected: isFront
            Row {
                id: row
                anchors.verticalCenter: parent.verticalCenter
                spacing: Style.stepSnug
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: Style.stepSnug; height: width; radius: width / 2
                    visible: tab.mood !== ""
                    color: tab.mood === "waiting" ? Theme.waiting : tab.mood === "failed" ? Theme.danger : Theme.accent
                }
                Text {
                    textFormat: Text.PlainText   // what programs and folders say is never read as markup
                    id: name
                    anchors.verticalCenter: parent.verticalCenter
                    // Too long for its room, a folder gives up the one above it first: "…/site/assets" is "assets".
                    readonly property string label: tab.pane ? tab.pane.label : ""
                    text: whole.advanceWidth > bar.most ? label.replace(/^.*\/(?=[^/])/, "") : label
                    TextMetrics { id: whole; font: name.font; text: name.label }
                    horizontalAlignment: Text.AlignLeft
                    width: Math.min(Math.ceil(implicitWidth), bar.most)
                    elide: Text.ElideRight
                    color: tab.isFront || area.containsMouse ? Theme.foreground : Theme.withAlpha(Theme.foreground, Style.textDim)
                    font.family: Style.monoFamily
                    font.pixelSize: bar.compact ? Style.micro : Style.caption
                    font.weight: tab.isFront ? Font.DemiBold : Font.Normal
                }
                Text {
                    textFormat: Text.PlainText   // what programs and folders say is never read as markup
                    anchors.verticalCenter: parent.verticalCenter
                    visible: bar.tabs.length > 1
                    opacity: tab.isFront || area.containsMouse || closeArea.containsMouse ? 1 : 0   // it keeps its room: no tab moves under the pointer
                    text: "×"
                    font.family: Style.uiFamily; font.pixelSize: Style.caption
                    color: closeArea.containsMouse ? Theme.foreground : Theme.withAlpha(Theme.foreground, Style.textDim)
                    Accessible.role: Accessible.Button
                    Accessible.name: Words.tr("Close the tab {name}", { name: name.label })
                    Accessible.onPressAction: bar.closing(tab.modelData)
                    MouseArea { id: closeArea; anchors.fill: parent; anchors.margins: -Style.stepTight; hoverEnabled: true; onClicked: bar.closing(tab.modelData) }
                }
            }
            Rectangle {
                visible: tab.isFront
                anchors.bottom: parent.bottom; anchors.bottomMargin: Style.stepSnug
                width: parent.width; height: Style.stepHair; radius: height / 2
                color: Theme.accent
            }
            Item {
                id: words
                anchors.centerIn: row
                width: row.width + Style.stepTight * 2; height: row.height + Style.stepTight
                property real radius: Style.stepTight
                FocusRing { target: words; shown: bar.activeFocus && tab.isFront }
            }
            MouseArea {
                id: area
                anchors.fill: parent; anchors.margins: -Style.stepTight
                z: -1
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                cursorShape: Qt.PointingHandCursor
                onClicked: mouse => mouse.button === Qt.MiddleButton ? bar.closing(tab.modelData) : bar.chosen(tab.modelData)
            }
        }
    }
}
