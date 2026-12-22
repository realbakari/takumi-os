// Where you are in something longer than its room: a hairline at its edge, as tall a share of it as what shows.
// visibleArea follows the content's origin, the bottom-up list's negative one too.
import QtQuick
import "../Look"

Rectangle {
    required property Flickable flick
    visible: flick.visible && flick.visibleArea.heightRatio < 1
    anchors.right: parent.right
    anchors.rightMargin: Style.stepTight
    width: Style.hairline * 2
    height: Math.min(flick.height, Math.max(Style.stepRegion, flick.height * flick.visibleArea.heightRatio))
    y: flick.y + Math.max(0, Math.min(flick.height - height, flick.height * flick.visibleArea.yPosition))
    radius: Style.hairline
    color: flick.moving ? Theme.accent : Theme.tint(Style.rimTop)
    Behavior on color { ColorAnimation { duration: Style.recolor } }
}
