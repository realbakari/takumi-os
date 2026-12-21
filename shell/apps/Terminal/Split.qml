// Two panes (or splits) side by side or one above the other, and the line between them, dragged to share the
// room. TerminalPage builds the tree: splitting a pane puts a Split where it was, closing one puts its partner back.
import QtQuick
import "../Look"

Item {
    id: split
    property bool across: true          // side by side; false: one above the other
    property real ratio: 0.5
    property Item first: null
    property Item second: null
    readonly property bool isSplit: true

    function place() {
        const gap = Sizes.splitGap;
        if (!first || !second) return;
        if (across) {
            const w = Math.round((width - gap) * ratio);
            first.x = 0; first.y = 0; first.width = w; first.height = height;
            second.x = w + gap; second.y = 0; second.width = width - w - gap; second.height = height;
        } else {
            const h = Math.round((height - gap) * ratio);
            first.x = 0; first.y = 0; first.width = width; first.height = h;
            second.x = 0; second.y = h + gap; second.width = width; second.height = height - h - gap;
        }
    }
    onWidthChanged: place()
    onHeightChanged: place()
    onRatioChanged: place()
    onFirstChanged: place()
    onSecondChanged: place()
    onAcrossChanged: place()

    // The ground the gap shows, the screens' own colour, so the gap reads as room, not as a hole.
    Rectangle { anchors.fill: parent; z: -1; color: Theme.background }

    // The line between: a gap with a hairline in it, the pointer's resize shape over it.
    Item {
        id: divider
        z: 2
        x: split.across && split.first ? split.first.width : 0
        y: !split.across && split.first ? split.first.height : 0
        width: split.across ? Sizes.splitGap : split.width
        height: split.across ? split.height : Sizes.splitGap
        Rectangle {
            anchors.centerIn: parent
            width: split.across ? Style.hairline : parent.width
            height: split.across ? parent.height : Style.hairline
            color: drag.containsMouse || drag.pressed ? Theme.accent : Theme.tint(Style.lineHair)
        }
        MouseArea {
            id: drag
            anchors.fill: parent
            anchors.margins: -Style.stepTight
            hoverEnabled: true
            cursorShape: split.across ? Qt.SizeHorCursor : Qt.SizeVerCursor
            onPositionChanged: mouse => {
                if (!pressed) return;
                const p = mapToItem(split, mouse.x, mouse.y);
                const r = split.across ? p.x / split.width : p.y / split.height;
                split.ratio = Math.max(0.15, Math.min(0.85, r));
            }
            onDoubleClicked: split.ratio = 0.5
        }
    }
}
