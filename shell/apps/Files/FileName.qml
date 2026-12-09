// A file's name where room is short: what comes before its ending gives way first, at its end, and the ending
// stays, because the ending says what the file is ("a-very-long-na….txt"). A name that fits is drawn whole. A
// folder, or a name whose only dot leads (".bashrc"), has no ending to keep and gives way at its end.
import QtQuick
import "../Look"
import "../Parts"

Item {
    id: called
    property string name: ""
    property bool folder: false
    property real dim: 1
    property int weight: Font.Medium
    property int pixelSize: Style.body
    readonly property var parts: {
        const m = folder ? null : name.match(/^(.+?)(\.[A-Za-z0-9]{1,6})$/);
        return m ? [m[1], m[2]] : [name, ""];
    }
    implicitWidth: stem.implicitWidth + ending.implicitWidth
    implicitHeight: stem.implicitHeight

    Label {
        id: stem
        anchors.verticalCenter: parent.verticalCenter
        width: Math.max(0, Math.min(implicitWidth, called.width - ending.implicitWidth))
        text: called.parts[0]
        elide: Text.ElideRight
        dim: called.dim
        font.weight: called.weight
        font.pixelSize: called.pixelSize
    }
    Label {
        id: ending
        anchors { left: stem.right; verticalCenter: parent.verticalCenter }
        visible: text !== ""
        text: called.parts[1]
        dim: called.dim
        font.weight: called.weight
        font.pixelSize: called.pixelSize
    }
}
