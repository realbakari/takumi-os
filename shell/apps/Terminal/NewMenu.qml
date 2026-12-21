// What the + opens: a tab, a scratch tab (an empty folder that goes with the tab) or a sandbox (your home only
// to read, no network, its own empty folder to write in). Grown from the +.
import QtQuick
import "../Look"
import "../Parts"

Popover {
    id: menu
    signal chosen(string kind)
    width: Sizes.menuWidth
    height: body.implicitHeight + Style.menuPad * 2
    transformOrigin: Item.TopLeft
    function first() { tabRow.forceActiveFocus(); }
    Column {
        id: body
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: Style.menuPad }
        MenuRow { id: tabRow; words: Words.tr("New tab"); meaning: Words.tr("In the folder you are in"); keys: "Ctrl+Shift+T"; onClicked: menu.chosen("tab"); KeyNavigation.down: scratchRow }
        MenuRow { id: scratchRow; words: Words.tr("Scratch"); meaning: Words.tr("An empty folder, gone when the tab closes"); keys: "Ctrl+Shift+X"; onClicked: menu.chosen("scratch"); KeyNavigation.up: tabRow; KeyNavigation.down: sandboxRow }
        MenuRow { id: sandboxRow; words: Words.tr("Sandbox"); meaning: Words.tr("Your home only to read, no network: try things that are not yet trusted"); keys: "Ctrl+Shift+B"; onClicked: menu.chosen("sandbox"); KeyNavigation.up: scratchRow; KeyNavigation.down: windowRow }
        MenuRow { id: windowRow; words: Words.tr("New window"); keys: "Ctrl+Shift+N"; onClicked: menu.chosen("window"); KeyNavigation.up: sandboxRow }
    }
    Keys.onEscapePressed: open = false
}
