// What a step or a list's item holds, one block under another. Part.qml draws each, and is loaded by its name: the two
// hold each other.
import QtQuick
import "../Look"

Column {
    id: holds
    property var blocks: []
    property var guide: null
    Repeater {
        model: holds.blocks
        delegate: Loader {
            required property var modelData
            required property int index
            width: holds.width
            Component.onCompleted: setSource("Part.qml", { block: modelData, guide: holds.guide, first: index === 0, inner: true })
        }
    }
}
