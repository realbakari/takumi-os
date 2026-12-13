// A shared translucent wash and a curved highlight for raised controls.
import QtQuick
import "../Look"

Item {
    id: bevel
    property real radius: Style.rowRadius
    property bool down: false
    property bool lit: false               // on, or the selection: the outline takes the accent
    property real focusX: 0.5              // normalized 0..1 pointer X along the control
    property bool tracking: false          // pointer is over the control
    readonly property bool light: Theme.mode === "light"
    readonly property color rimColor: lit ? Theme.accentTint(down ? 0.44 : 0.32) : Theme.tint(down ? 0.18 : (light ? 0.14 : 0.15))
    readonly property real effectiveRadius: Math.max(0, Math.min(radius, width / 2, height / 2))
    anchors.fill: parent

    // Even round ends need a light source. A short wash rolls around the
    // corners and reverses when the control sinks under the pointer.
    Rectangle {
        anchors.fill: parent
        radius: bevel.effectiveRadius
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.rgba(1, 1, 1, bevel.down ? 0 : bevel.light ? 0.58 : 0.14) }
            GradientStop { position: 0.46; color: Qt.rgba(1, 1, 1, bevel.down ? 0 : bevel.light ? 0.24 : 0.035) }
            GradientStop { position: 1; color: Qt.rgba(1, 1, 1, bevel.down ? 0.10 : 0) }
        }
    }

    // Perimeter 1px hairline border (GPU Scene Graph rounded rect).
    Rectangle {
        anchors.fill: parent
        radius: bevel.effectiveRadius
        color: "transparent"
        border.width: Style.hairline
        border.color: bevel.rimColor
        Behavior on border.color { ColorAnimation { duration: Style.recolor } }
    }

    Loader {
        anchors.fill: parent
        active: bevel.visible && Style.glow && Theme.glassAllowed
        sourceComponent: GlassEdge {
            radius: bevel.effectiveRadius
            tracking: bevel.tracking
            focusX: bevel.focusX
            lit: bevel.lit
            down: bevel.down
        }
    }
}
