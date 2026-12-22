// A light running along a surface's edge while Intent thinks: over the top from left to right, then back under
// the bottom, along the straight parts only. Two thin gradients, no glow: with software rendering or
// reduced motion the edge only lights, and stays still. See docs/voice.md.
import QtQuick
import "../Look"

Item {
    id: shimmer
    property real radius: 0
    property bool running: false
    property real t: 0                     // 0..2: across the top, then back along the bottom
    readonly property real span: Math.max(0, width - radius * 2)
    opacity: running ? 1 : 0
    visible: opacity > 0 && span > Style.space(8)
    Behavior on opacity { id: shimmerFade; NumberAnimation { duration: shimmerFade.targetValue > 0 ? Style.enter * 2 : Style.exit * 2 } }

    NumberAnimation on t {
        running: shimmer.running && Style.continuousMotion
        loops: Animation.Infinite
        from: 0; to: 2; duration: 2600
        easing.type: Easing.Linear
    }

    component Spark: Item {
        id: spark
        property real at: 0                // 0..1 along the straight part
        property real strength: 1
        x: shimmer.radius; width: shimmer.span; height: Style.hairline * 1.5
        clip: true
        Rectangle {
            width: Math.max(Style.space(60), parent.width * 0.32)
            height: parent.height
            x: !Style.continuousMotion ? (parent.width - width) / 2 : spark.at * (parent.width + width) - width
            opacity: spark.strength
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: Theme.accentTint(0) }
                GradientStop { position: 0.5; color: Theme.withAlpha(Theme.accent, 0.95) }
                GradientStop { position: 1; color: Theme.accentTint(0) }
            }
        }
    }
    Spark { y: 0; at: Math.min(1, shimmer.t); strength: shimmer.t <= 1 || !Style.continuousMotion ? 1 : 0 }
    Spark { y: shimmer.height - height; at: Math.max(0, 1 - (shimmer.t - 1)); strength: shimmer.t > 1 || !Style.continuousMotion ? 0.7 : 0 }
}
