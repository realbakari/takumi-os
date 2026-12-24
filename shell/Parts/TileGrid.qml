// Both Palette grids share the keyboard selection with a moving pointer. A delegate
// moving under a still pointer reports a different local position but the same scene
// position. Ignore that report, including fractional rounding during a scroll.
import QtQuick
import "../Look"

GridView { // ends: Open.qml puts a ListRail beside each scrolling grid. The app strip fits in one row.
    property int columns: Style.appColumns
    signal pointed(int index)
    property point pointer: Qt.point(-1, -1)
    function pointerAt(item, x, y, index) {
        const p = item.mapToItem(null, x, y), seen = pointer.x >= 0;
        if (seen && Math.abs(p.x - pointer.x) < 1 && Math.abs(p.y - pointer.y) < 1) return;
        pointer = p;
        if (seen && !dragging && index !== currentIndex) pointed(index);
    }
    onVisibleChanged: pointer = Qt.point(-1, -1)

    function page(direction) {
        if (!count) return;
        const rows = Math.max(1, Math.floor(height / cellHeight));
        currentIndex = Math.max(0, Math.min(count - 1, currentIndex + direction * rows * columns));
    }

    cellWidth: Math.max(1, Math.floor(width / columns))
    cacheBuffer: 2 * cellHeight
    highlightMoveDuration: Style.quick
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    keyNavigationEnabled: false
}
