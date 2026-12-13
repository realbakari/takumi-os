// Re-read the same file on each lock. The chooser and the saved PNG use the same centred square.
import QtQuick
import Quickshell.Widgets
import "../Look"

ClippingRectangle {
    id: photo
    property string path: ""
    readonly property bool ready: image.status === Image.Ready
    readonly property bool failed: image.status === Image.Error
    radius: width / 2
    color: "transparent"
    Image {
        id: image
        anchors.fill: parent
        source: photo.path
        sourceSize: Qt.size(512, 512)
        autoTransform: true
        asynchronous: true
        cache: false
        fillMode: Image.PreserveAspectCrop
    }
}
