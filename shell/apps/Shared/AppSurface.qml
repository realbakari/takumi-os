// The light above a Takumi workspace. One window per app, so activation
// follows Qt's application state. The page draws over this, including any
// opaque paper or preview. Nothing here takes focus or changes hit testing.
import QtQuick
import QtQuick.Shapes
import "../Look"

Item {
    id: surface
    anchors.fill: parent
    readonly property bool front: Qt.application.state === Qt.ApplicationActive
    property real sun: Style.solarAzimuth(Theme.phase)
    Behavior on sun { NumberAnimation { duration: Style.duration(Style.retint); easing.type: Easing.InOutCubic } }
    property color sky: Theme.accent
    Behavior on sky { ColorAnimation { duration: Style.retint } }

    // Keep the reading area on the palette's solid background. Fade the
    // header into it within a fixed depth, even in a full-height column.
    // Stretch a unit semicircle into a band. The brightest part stays
    // aligned with the top edge while the window changes size.
    Item {
        width: parent.width
        height: Math.min(parent.height, Style.field * 4)
        clip: true
        opacity: surface.front ? 1 : Style.textFaint
        Behavior on opacity { NumberAnimation { duration: Style.calmFade } }
        Shape {
            id: wash
            width: parent.height
            height: width
            x: parent.width * surface.sun
            transform: Scale { xScale: Math.max(1, wash.parent.width / Math.max(1, wash.width)) }
            ShapePath {
                strokeWidth: -1
                fillGradient: RadialGradient {
                    centerX: 0; centerY: 0
                    focalX: 0; focalY: 0
                    centerRadius: Math.max(1, wash.height)
                    GradientStop { position: 0; color: Theme.withAlpha(surface.sky, Style.fillSelected) }
                    GradientStop { position: 0.5; color: Theme.withAlpha(surface.sky, Style.lockGhost) }
                    GradientStop { position: 1; color: Theme.withAlpha(surface.sky, 0) }
                }
                startX: -wash.width; startY: 0
                PathLine { x: wash.width; y: 0 }
                PathLine { x: wash.width; y: wash.height }
                PathLine { x: -wash.width; y: wash.height }
                PathLine { x: -wash.width; y: 0 }
            }
        }
    }
    // A narrow glint at the same azimuth as the Core. Its reach extends
    // on activation, without animating the page or its text.
    Item {
        anchors.fill: parent
        clip: true
        Rectangle {
            height: Style.stepHair
            width: parent.width * (surface.front ? 1 : Style.markRest)
            x: parent.width * surface.sun - width / 2
            opacity: surface.front ? Style.rimLit : Style.lineHair
            Behavior on opacity { NumberAnimation { duration: Style.calmFade } }
            Behavior on width { NumberAnimation { duration: Style.fold; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.easeEnter } }
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: Theme.withAlpha(surface.sky, 0) }
                GradientStop { position: 0.5; color: surface.sky }
                GradientStop { position: 1; color: Theme.withAlpha(surface.sky, 0) }
            }
        }
    }
}
