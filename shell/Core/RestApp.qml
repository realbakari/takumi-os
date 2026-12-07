// One of the apps the Core at rest offers when nothing is open (Rest.qml's faces): its icon in a slot the size of
// a strip's mark, as quiet as the marks of windows you are not in; under the pointer it lights and is whole, and
// a press opens the app. Its own file: Quickshell would not load it as an inline component of Rest.qml.
import QtQuick
import Quickshell.Widgets
import "../Look"
import "../Parts"

Rectangle {
    id: face
    required property string modelData           // the app's desktop id
    property Item owner: null                    // Core/Rest.qml: icons, names, hover words and launching
    readonly property var entry: owner ? owner.entryOf(modelData) : null
    readonly property string name: owner ? owner.nameFor(modelData, entry) : modelData
    readonly property string source: owner ? owner.iconFor(modelData, entry) : ""
    readonly property string hint: "Open " + (name || "this app")
    Accessible.role: Accessible.Button
    Accessible.name: hint
    Accessible.onPressAction: if (owner) owner.launch(modelData)
    anchors.verticalCenter: parent.verticalCenter
    width: Style.restMark; height: Style.restMark; radius: Style.slotRadius
    color: faceArea.pressed ? Theme.tint(Style.fillPressed) : faceArea.containsMouse ? Theme.tint(Style.fillHover) : "transparent"
    scale: faceArea.pressed ? Style.press : 1
    Behavior on scale { NumberAnimation { duration: Style.quick; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.easeOut } }
    IconImage {
        id: faceIcon
        anchors.centerIn: parent
        implicitSize: Style.restMarkIcon
        source: face.source
        visible: face.source !== ""
        opacity: faceArea.containsMouse ? 1 : Style.markRest
    }
    // No icon anywhere: the app's first letter, as quiet as an icon would be.
    Label {
        anchors.centerIn: parent
        visible: !faceIcon.visible
        text: (face.name || "?").charAt(0).toUpperCase()
        font.pixelSize: Style.restSmall; font.weight: Font.DemiBold
        dim: Style.textMicro
    }
    MouseArea {
        id: faceArea
        anchors.fill: parent
        scale: 1 / face.scale
        hoverEnabled: true; cursorShape: Qt.PointingHandCursor
        onContainsMouseChanged: if (face.owner) face.owner.hover(face, containsMouse)
        onClicked: if (face.owner) face.owner.launch(face.modelData)
    }
}
