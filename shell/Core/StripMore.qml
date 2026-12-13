// A press goes to the nearest hidden window, the right button shows the rest of that end of the strip.
import QtQuick
import "../Look"
import "../Parts"

Rectangle {
    id: more
    property Item owner: null
    property int count: 0
    property var target: null
    readonly property bool before: !!owner && !!target && owner.marks[owner.markSpan.first - 1]?.windowId === target.windowId
    readonly property bool menuOn: !!owner?.menuMark?.more && owner.menuMark.windowId === target?.windowId
    anchors.verticalCenter: parent.verticalCenter
    visible: count > 0
    width: moreWord.implicitWidth + Style.stepGroup; height: Style.restMark; radius: Style.slotRadius
    color: menuOn || moreArea.containsMouse ? Theme.accentTint(Style.fillTileOn) : Theme.tint(Style.fillField)
    Behavior on color { ColorAnimation { duration: Style.recolor } }
    readonly property string hint: Words.n(count, "{n} more window this way", "{n} more windows this way")
    Accessible.role: Accessible.Button
    Accessible.name: hint
    Accessible.onPressAction: go()
    function go() {
        if (!target || !owner) return;
        owner.closeMenu();
        owner.niri.focusWindow(target.windowId);
    }
    Label {
        id: moreWord
        anchors.centerIn: parent
        text: "+" + more.count; font.pixelSize: Style.restSmall
        dim: moreArea.containsMouse || more.menuOn ? 1 : Style.textDim
    }
    MouseArea {
        id: moreArea
        anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onContainsMouseChanged: {
            if (!more.owner) return;
            if (more.menuOn) more.owner.menuHover(containsMouse);
            else more.owner.hover(more, containsMouse);
        }
        onClicked: mouse => {
            if (mouse.button === Qt.LeftButton) more.go();
            else if (more.target && more.owner)
                more.owner.openMenu(Object.assign({}, more.target, { more: more.before ? "before" : "after" }), more);
        }
    }
}
