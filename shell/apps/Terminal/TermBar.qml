// A terminal window's bar: its tabs, the + for a new tab, scratch or sandbox, and at the right the sentence read off
// the pane in front ("~/Work/site  main · 5 commands · 1 failed · make running"). AppWindow's toolbar.
import QtQuick
import "../Look"
import "../Parts"

Item {
    id: bar
    property Item terminal
    property Item menu
    implicitWidth: tabRow.implicitWidth + Style.stepBlock * 2
    Row {
        id: tabRow
        anchors { left: parent.left; leftMargin: Style.stepBlock; top: parent.top; bottom: parent.bottom }
        spacing: Style.stepGroup
        TermTabs {
            tabs: bar.terminal ? bar.terminal.tabs : []
            front: bar.terminal ? bar.terminal.tab : null
            compact: tabs.length > 4
            onChosen: tab => bar.terminal.show(tab)
            onClosing: tab => bar.terminal.closeTab(tab)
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
        width: Math.min(implicitWidth, Math.max(0, parent.width - tabRow.width - Style.stepBlock * 2))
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
