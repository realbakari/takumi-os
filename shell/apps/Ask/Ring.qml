// A step at work: three quarters of a ring that turns, as the Core's ring does for a conversation at work. The
// one thing that moves in the window while a step runs; with reduced motion, or drawn without a GPU, it rests.
import QtQuick
import QtQuick.Shapes
import "../Look"

Item {
    id: ring
    property int size: AskStyle.ring
    property color color: Theme.withAlpha(Theme.foreground, Style.textDim)
    width: size; height: size
    Shape {
        visible: GraphicsInfo.api !== GraphicsInfo.Software || AskStyle.insideViewport(this)
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        RotationAnimation on rotation { running: ring.visible && Style.continuousMotion; from: 0; to: 360; duration: Style.sweep; loops: Animation.Infinite }
        ShapePath {
            strokeColor: ring.color
            strokeWidth: 1.6
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            PathSvg { path: "M " + ring.size / 2 + " 1 A " + (ring.size / 2 - 1) + " " + (ring.size / 2 - 1) + " 0 1 1 1 " + ring.size / 2 }
        }
    }
}
