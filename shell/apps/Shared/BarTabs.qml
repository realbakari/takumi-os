// An app's tabs in its window's bar (AppWindow's toolbar): the words, the current one in full ink and
// semibold over a short accent line, the others dim; a tab may carry a count, small after its word. One Tab stop: Left and Right move between them, and
// the ring is round the current tab. implicitWidth is what they need, so the window's minimum width keeps
// them clear of its controls (AppWindow.qml).
import QtQuick
import "../Look"
import "../Parts"

Row {
    id: bar
    property var tabs: []             // [{id, label, count}], the labels already in the person's language; count may be left out
    property string current: ""
    property bool compact: false      // a narrow window: caption size, closer together
    signal chosen(string id)
    spacing: compact ? Style.stepGroup : Style.stepRegion
    activeFocusOnTab: true
    Accessible.role: Accessible.PageTabList
    readonly property int at: Math.max(0, tabs.findIndex(t => t.id === current))
    // An app may hand the focus to the page it opens (Calendar's days, Vault's search); from the keys the
    // focus stays on the tabs, so Left and Right go on walking them.
    function step(by) {
        if (!tabs.length) return;
        const next = (at + by + tabs.length) % tabs.length;
        chosen(tabs[next].id);
        Qt.callLater(() => bar.forceActiveFocus());
    }
    Keys.onLeftPressed: step(-1)
    Keys.onRightPressed: step(1)

    Repeater {
        id: tabRepeater
        model: bar.tabs
        delegate: Item {
            id: tab
            required property var modelData
            required property int index
            readonly property bool chosen: bar.current === modelData.id
            width: tabText.implicitWidth + (tabCount.visible ? tabCount.implicitWidth + Style.stepTight : 0)
            height: Style.barHeight
            Accessible.role: Accessible.PageTab
            Accessible.name: modelData.label + (modelData.count ? ", " + modelData.count : "")
            Accessible.selected: chosen
            Accessible.onPressAction: bar.chosen(modelData.id)
            Text {
                id: tabText
                anchors.verticalCenter: parent.verticalCenter
                text: tab.modelData.label
                color: tab.chosen || tabArea.containsMouse ? Theme.foreground : Theme.withAlpha(Theme.foreground, Style.textDim)
                font.family: Style.uiFamily
                font.pixelSize: bar.compact ? Style.caption : Style.body
                font.weight: tab.chosen ? Font.DemiBold : Font.Normal
            }
            Text {
                id: tabCount
                visible: !!tab.modelData.count
                anchors { left: tabText.right; leftMargin: Style.stepTight; baseline: tabText.baseline }
                text: String(tab.modelData.count ?? "")
                color: Theme.withAlpha(Theme.foreground, Style.textDim)
                font.family: Style.uiFamily
                font.pixelSize: Style.micro
                font.weight: Font.Medium
                font.features: ({ "tnum": 1 })
            }
            Rectangle {
                visible: tab.chosen
                anchors.bottom: parent.bottom; anchors.bottomMargin: Style.stepSnug
                width: parent.width; height: Style.stepHair; radius: height / 2
                color: Theme.accent
            }
            // The ring sits round the words, not the whole band's height.
            Item {
                id: words
                x: -Style.stepTight
                anchors.verticalCenter: tabText.verticalCenter
                width: tab.width + Style.stepTight * 2; height: tabText.height + Style.stepTight
                property real radius: Style.stepTight
                FocusRing { target: words; shown: bar.activeFocus && tab.chosen }
            }
            MouseArea {
                id: tabArea
                anchors.fill: parent; anchors.margins: -Style.stepTight
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: bar.chosen(tab.modelData.id)
            }
        }
    }
}
