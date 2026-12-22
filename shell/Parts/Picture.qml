// A picture cut to a rounded shape: an album's cover, a photo, a recording's first frame. The cut is a shader, which
// draws nothing without a GPU: there the picture is cut square. What lies in it as a child (a length, a mark) is
// drawn over the picture and cut with it.
import QtQuick
import Quickshell.Widgets
import "../Look"

Item {
    id: picture
    property url source: ""
    property real radius: Style.slotRadius
    property color ground: "transparent"     // under the picture, and in its place while it is read
    property real sharp: 1                   // how many times its size it is read at
    property int fillMode: Image.PreserveAspectCrop
    property bool cache: true
    property real shown: 1                   // the picture's own strength
    readonly property alias status: image.status
    readonly property alias image: image     // for a canvas that draws it where there is no GPU
    readonly property bool ready: image.status === Image.Ready
    readonly property bool shaded: GraphicsInfo.api !== GraphicsInfo.Software
    default property alias over: inside.data

    ClippingRectangle { id: rounded; anchors.fill: parent; visible: picture.shaded; radius: picture.radius; color: picture.ground }
    Rectangle { id: square; anchors.fill: parent; visible: !picture.shaded; clip: true; color: picture.ground }
    Item {
        id: inside
        parent: picture.shaded ? rounded.contentItem : square   // in it, not over it: only what is in it is cut
        anchors.fill: parent
        Image {
            id: image
            anchors.fill: parent
            source: picture.source
            sourceSize: Qt.size(Math.round(width * picture.sharp), Math.round(height * picture.sharp))
            fillMode: picture.fillMode
            asynchronous: true
            cache: picture.cache
            smooth: true
            opacity: picture.ready ? picture.shown : 0
            Behavior on opacity { NumberAnimation { duration: Style.fade } }
        }
    }
}
