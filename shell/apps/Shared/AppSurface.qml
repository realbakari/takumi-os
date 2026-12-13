// The light above a Takumi workspace. One window per app, so activation
// follows Qt's application state. The page draws over this, including any
// opaque paper or preview. Nothing here takes focus or changes hit testing.
import QtQuick
import "../Look"

Item {
    id: surface
    anchors.fill: parent
    readonly property bool front: Qt.application.state === Qt.ApplicationActive
    readonly property real sun: Style.solarAzimuth(Theme.phase)
    property color sky: Theme.accent
    Behavior on sky { ColorAnimation { duration: Style.retint } }

    // Keep the reading area on the palette's solid background. Fade the
    // header into it within a fixed depth, even in a full-height column.
    Rectangle {
        width: parent.width
        height: Math.min(parent.height, Style.field * 4)
        opacity: surface.front ? 1 : Style.textFaint
        Behavior on opacity { NumberAnimation { duration: Style.calmFade } }
        gradient: Gradient {
            GradientStop { position: 0; color: Theme.withAlpha(surface.sky, Style.fillSelected) }
            GradientStop { position: 0.48; color: Theme.withAlpha(surface.sky, Style.lockGhost) }
            GradientStop { position: 1; color: Theme.withAlpha(surface.sky, 0) }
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
