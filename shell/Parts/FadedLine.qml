// The line of the start, restart and login screens and the Lock: one colour, fading out over a fifth of its length at
// each end, as install/plymouth/render.qml draws it for the splash.
import QtQuick

Rectangle {
    id: line
    property color hue
    property real strength: 1
    readonly property color full: Qt.rgba(hue.r, hue.g, hue.b, hue.a * strength)
    readonly property color none: Qt.rgba(hue.r, hue.g, hue.b, 0)
    color: "transparent"
    gradient: Gradient {
        orientation: Gradient.Horizontal
        GradientStop { position: 0; color: line.none }
        GradientStop { position: 0.2; color: line.full }
        GradientStop { position: 0.8; color: line.full }
        GradientStop { position: 1; color: line.none }
    }
}
