// A terminal window's bar: its tabs, the + for a new tab, scratch or sandbox, and at the right the sentence read off
// the pane in front ("~/Work/site  main · 5 commands · 1 failed · make running"). AppWindow's toolbar.
import QtQuick
import "../Look"
import "../Parts"

Item {
    id: bar
    property Item terminal
    property Item menu
    // What the bar cannot do without, which is the window's least width too: one tab and the +. More tabs share the
    // room there is, and scroll past it: opening one never pushes the window wider.
    implicitWidth: Sizes.tabMax + plus.width + Style.stepGroup + Style.stepBlock * 2
    readonly property real room: Math.max(0, width - plus.width - Style.stepGroup - Style.stepBlock * 2)
    Row {
        id: tabRow
        anchors { left: parent.left; leftMargin: Style.stepBlock; top: parent.top; bottom: parent.bottom }
        spacing: Style.stepGroup
        Item {
            width: Math.min(tabs.implicitWidth, bar.room)
            height: parent.height
            Flickable {
                id: strip
                // A little past its place on every side, where the focus ring is drawn
                anchors { fill: parent; leftMargin: -Style.stepItem; rightMargin: -Style.stepItem }
                leftMargin: Style.stepItem; rightMargin: Style.stepItem
                contentWidth: tabs.implicitWidth; contentHeight: height
                flickableDirection: Flickable.HorizontalFlick
                boundsBehavior: Flickable.StopAtBounds
                interactive: contentWidth > bar.room
                clip: interactive
                readonly property real most: Math.max(0, contentWidth + rightMargin - width)
                // The tab in front is always in sight.
                function follow() {
                    const t = tabs.frontTab;
                    if (!t) return;
                    const seen = Math.max(t.x + t.width + Style.stepBlock - (width - leftMargin), Math.min(contentX, t.x - Style.stepBlock - leftMargin));
                    contentX = interactive ? Math.max(-leftMargin, Math.min(most, seen)) : -leftMargin;
                }
                onWidthChanged: Qt.callLater(follow)
                onContentWidthChanged: Qt.callLater(follow)
                TermTabs {
                    id: tabs
                    height: strip.height
                    room: bar.room
                    tabs: bar.terminal ? bar.terminal.tabs : []
                    front: bar.terminal ? bar.terminal.tab : null
                    compact: tabs.length > 4
                    onFrontTabChanged: Qt.callLater(strip.follow)
                    onChosen: tab => bar.terminal.show(tab)
                    onClosing: tab => bar.terminal.closeTab(tab)
                }
                WheelHandler {
                    enabled: strip.interactive
                    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                    onWheel: event => {
                        const by = Math.abs(event.angleDelta.x) > Math.abs(event.angleDelta.y) ? event.angleDelta.x : event.angleDelta.y;
                        strip.contentX = Math.max(-strip.leftMargin, Math.min(strip.most, strip.contentX - by / 2));
                    }
                }
            }
            Fades { view: strip; ground: Theme.surface }
            Follow { view: strip }
        }
        Act {
            id: plus
            anchors.verticalCenter: parent.verticalCenter
            flat: true
            words: "+"
            accessibleName: Words.tr("New tab, scratch or sandbox")
            onClicked: if (bar.menu) { bar.menu.open = !bar.menu.open; if (bar.menu.open) bar.menu.first(); }
        }
    }
    Label {
        anchors { right: parent.right; rightMargin: Style.stepGroup; verticalCenter: parent.verticalCenter }
        readonly property real room: parent.width - tabRow.width - Style.stepBlock * 2 - Style.stepGroup
        visible: room > Style.space(80)      // a few letters of it say nothing
        width: Math.min(implicitWidth, room)
        elide: Text.ElideLeft
        horizontalAlignment: Text.AlignRight
        text: bar.terminal ? bar.terminal.sentence : ""
        font.family: Style.monoFamily
        font.pixelSize: Style.micro
        tracked: false
        dim: Style.textDim
    }
    // The menu opens under the +.
    Component.onCompleted: if (menu) menu.anchor = plus
}
