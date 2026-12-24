// One of the apps the Core at rest offers when nothing is open (Rest.qml's faces): its icon in a slot the size of
// a strip's mark, at full colour; under the pointer it rises, and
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
    readonly property string hint: Words.tr("Open {name}", { name: name || Words.tr("this app") })
    Accessible.role: Accessible.Button
    Accessible.name: hint
    Accessible.onPressAction: if (owner) owner.launch(modelData)
    anchors.verticalCenter: parent.verticalCenter
    width: Style.restMark; height: Style.restMark; radius: Style.slotRadius
    color: faceArea.pressed ? Theme.tint(Style.fillPressed) : faceArea.containsMouse ? Theme.tint(Style.fillHover) : "transparent"
    scale: faceArea.pressed ? Style.press : 1
    Behavior on scale { NumberAnimation { duration: Style.quick; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.easeOut } }
    // Keep the hit area stationary. Software rendering can show the
    // hover fill directly without redrawing two icons between targets.
    readonly property bool lift: faceArea.containsMouse && Style.continuousMotion
    // Its icon on its plate (Parts/AppIcon.qml), the same as the marks of windows beside it.
    AppIcon {
        anchors.centerIn: parent
        anchors.verticalCenterOffset: face.lift ? -Style.stepHair : 0
        Behavior on anchors.verticalCenterOffset { NumberAnimation { duration: Style.duration(67); easing.type: Easing.OutCubic } }
        size: Style.restMarkFace
        source: face.source
        name: face.name
        scale: face.lift ? 1.10 : 1
        Behavior on scale { NumberAnimation { duration: Style.duration(67); easing.type: Easing.OutCubic } }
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
