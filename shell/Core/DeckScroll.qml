// What a panel holds, in the room it has on this screen (Core.qml, surface). Taller than that (a small or closely scaled
// screen, larger text, many devices), it scrolls: by the wheel, a touchpad or a finger, and by the arrows and Page Up and
// Down, which the panel hands to key(). Keys, Sound, Displays, Connections, and Ask and agents (docs/shell.md).
import QtQuick
import "../Look"
import "../Parts"

Item {
    id: scroll
    default property alias held: page.flickableData
    property real tall: 0                          // the content, with the panel's edge over and under it
    readonly property bool longer: tall > height + 1
    anchors.fill: parent

    // A key the panel has no other use for: true when it moved the page.
    function key(event) {
        const step = ({ [Qt.Key_Down]: Style.rowHeight, [Qt.Key_Up]: -Style.rowHeight, [Qt.Key_PageDown]: height * 0.8, [Qt.Key_PageUp]: -height * 0.8 })[event.key];
        if (step === undefined || !longer) return false;
        page.contentY = Math.max(0, Math.min(tall - height, page.contentY + step));
        return true;
    }

    Flickable {
        id: page
        anchors.fill: parent
        contentWidth: width; contentHeight: scroll.tall
        interactive: scroll.longer
        clip: scroll.longer
        boundsBehavior: Flickable.StopAtBounds
    }
    ListRail { flick: page }
    Follow { view: page }
}
