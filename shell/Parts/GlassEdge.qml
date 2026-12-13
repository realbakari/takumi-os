// Light travels around the whole outline, including the ends of a capsule.
// The centre is a hole. Text, icons and hit testing never move with the light.
// See https://doc.qt.io/qt-6/qml-qtquick-pathrectangle.html
import QtQuick
import QtQuick.Shapes
import "../Look"

Shape {
    id: edge
    property real radius: height / 2
    property bool tracking: false
    property real focusX: 0.5
    property bool down: false
    property bool lit: false
    readonly property bool light: Theme.mode === "light"
    readonly property real inset: Style.hairline
    readonly property real corner: Math.min(radius, width / 2, height / 2)
    property real sun: Style.solarAzimuth(Theme.phase)
    Behavior on sun { NumberAnimation { duration: Style.duration(Style.retint); easing.type: Easing.InOutSine } }
    property real direction: tracking && Style.continuousMotion ? Math.max(0, Math.min(1, focusX)) : sun
    Behavior on direction { NumberAnimation { duration: Style.quick; easing.type: Easing.OutCubic } }
    readonly property color shine: lit ? Theme.accentTint(0.78)
        : Qt.rgba(1, 1, 1, tracking ? 0.84 : light ? 0.92 : 0.52)
    readonly property color bounce: lit ? Theme.accentTint(0.46) : Qt.rgba(1, 1, 1, light ? 0.72 : 0.30)
    readonly property color shade: Qt.rgba(0, 0, 0, light ? 0.21 : 0.30)
    preferredRendererType: Shape.CurveRenderer
    visible: width > 2 * inset && height > 2 * inset

    ShapePath {
        strokeColor: "transparent"
        strokeWidth: -1
        fillRule: ShapePath.OddEvenFill
        fillGradient: LinearGradient {
            // Tilt the light without rebuilding the paths on pointer motion.
            x1: edge.width / 2 + (edge.direction - 0.5) * edge.height * 0.42
            x2: edge.width - x1
            y1: edge.down ? edge.height : 0
            y2: edge.down ? 0 : edge.height
            GradientStop { position: 0; color: edge.shine }
            GradientStop { position: 0.23; color: edge.light ? edge.shade : Theme.tint(0.18) }
            GradientStop { position: 0.54; color: edge.shade }
            GradientStop { position: 0.84; color: Theme.tint(0.08) }
            GradientStop { position: 1; color: edge.bounce }
        }
        PathRectangle { width: edge.width; height: edge.height; radius: edge.corner }
        PathRectangle {
            x: edge.inset; y: edge.inset
            width: Math.max(0, edge.width - 2 * edge.inset)
            height: Math.max(0, edge.height - 2 * edge.inset)
            radius: Math.max(0, edge.corner - edge.inset)
        }
    }
}
