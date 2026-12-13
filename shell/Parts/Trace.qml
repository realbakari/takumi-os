// The horizon's light running along a surface's top edge (its bottom edge with below): from the middle out to
// both corners, then gone. The Core plays it each time it opens, along the edge that faces the screen, so every
// surface seems to grow out of the line across the Sky.
// One short motion, no glow: it plays the same with or without a GPU, and not at all with reduced motion.
import QtQuick
import "../Look"

Item {
    id: trace
    property real radius: 0                    // the surface's corner: the light runs only along the straight part
    property bool below: false                 // the line on the bottom edge, its bloom spilling upward
    height: Style.space(2)
    opacity: 0
    property real spread: 0                    // 0..1 of the straight part; a fraction, as the Core is still growing

    function play() {
        run.stop();
        if (Style.reduceMotion || width <= radius * 2) return;
        run.start();
    }

    Rectangle {
        id: line
        anchors.horizontalCenter: parent.horizontalCenter
        y: trace.below ? trace.height - height : 0
        height: Style.hairline * 1.5
        width: Math.max(0, trace.width - trace.radius * 2) * trace.spread
        gradient: Gradient {
            id: lightRamp
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: Theme.accentTint(0) }
            GradientStop { position: 0.5; color: Theme.withAlpha(Theme.accent, 0.95) }
            GradientStop { position: 1; color: Theme.accentTint(0) }
        }
    }

    // A soft bloom beside the line: light spilling into the glass, fading sideways (the gradient) and
    // inward (layers of falling depth that add up near the line).
    Repeater {
        model: [3, 6, 10, 15]
        Rectangle {
            required property var modelData
            anchors.horizontalCenter: parent.horizontalCenter
            y: trace.below ? trace.height - height : 0
            height: Style.space(modelData)
            width: line.width * (1 - modelData / 40)
            radius: height / 2
            opacity: 0.07
            gradient: lightRamp
        }
    }
    SequentialAnimation {
        id: run
        PropertyAction { target: trace; property: "spread"; value: 0 }
        PropertyAction { target: trace; property: "opacity"; value: 1 }
        NumberAnimation {
            target: trace; property: "spread"; to: 1
            duration: Style.morph; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.easeEnter
        }
        NumberAnimation { target: trace; property: "opacity"; to: 0; duration: Style.gentle(260); easing.type: Easing.BezierSpline; easing.bezierCurve: Style.easeExit }
    }
}
