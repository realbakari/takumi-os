// Shared by Quick settings and the Sound and Display decks. The icon, track
// and reading each have their own space, including at the ends of a drag.
import QtQuick
import "../Look"
import "../Parts"

Rectangle {
    id: level
    property string icon: "vol"
    property int value: 0                 // 0..100, as the system last said
    property string detail: ""            // output or application name
    property bool iconAction: false
    property string label: ""             // what a screen reader calls it: "Volume", "Brightness"
    Accessible.role: Accessible.Slider
    Accessible.name: label
    Accessible.description: (detail && detail !== label ? detail + ", " : "") + shown + "%"
    Accessible.onIncreaseAction: set(shown + 5)
    Accessible.onDecreaseAction: set(shown - 5)
    signal moved(int value)               // while you drag; the caller decides how often to act on it
    signal iconClicked()

    property int shown: value             // follows the pointer while dragging, the system otherwise
    readonly property bool dragging: area.pressed
    onValueChanged: if (!dragging) shown = value
    function set(v) { shown = Math.max(0, Math.min(100, Math.round(v))); moved(shown); }

    implicitHeight: Style.levelHeight
    radius: height / 2
    color: Theme.tint(0.07)
    Bevel {
        radius: parent.radius; z: 1
        down: level.dragging
        lit: level.dragging
        tracking: area.containsMouse || level.dragging
        focusX: level.dragging ? (rail.x + rail.position) / Math.max(1, level.width)
              : (level.width > 0 ? Math.max(0, Math.min(1, (area.x + area.mouseX) / level.width)) : 0.5)
    }
    activeFocusOnTab: true

    Keys.onPressed: event => {
        switch (event.key) {
        case Qt.Key_Right: case Qt.Key_Up: level.set(level.shown + 5); break;
        case Qt.Key_Left: case Qt.Key_Down: level.set(level.shown - 5); break;
        case Qt.Key_Home: level.set(0); break;
        case Qt.Key_End: level.set(100); break;
        default: return;
        }
        event.accepted = true;
    }

    Rectangle {
        anchors.fill: parent; anchors.margins: -Style.space(3)
        radius: parent.radius + Style.space(3)
        color: "transparent"; border.width: 2; border.color: Theme.accentTint(0.7)
        visible: level.activeFocus
    }

    Icon {
        x: (level.height - size) / 2
        anchors.verticalCenter: parent.verticalCenter
        name: level.icon; size: Style.iconSmall
        color: mute.containsMouse ? Theme.accent : Theme.foreground
        scale: mute.pressed ? Style.press : 1
    }
    Label {
        id: output
        x: level.height
        anchors.verticalCenter: parent.verticalCenter
        text: level.detail
        font.pixelSize: Style.caption
        // Reserve the same column across devices, mute changes and app rows.
        width: text ? Math.min(Style.space(96), Math.round(level.width * 0.28)) : 0
    }
    LevelReading {
        id: reading
        anchors.right: parent.right; anchors.rightMargin: Style.space(12)
        ink: Theme.foreground; shown: level.shown
    }

    Item {
        id: rail
        readonly property real clearance: level.height / 2
        x: output.x + output.width + clearance
        width: Math.max(1, reading.x - clearance - x)
        height: Style.space(6)
        anchors.verticalCenter: parent.verticalCenter
        property real position: width * Math.max(0, Math.min(1, level.shown / 100))
        Behavior on position { enabled: !level.dragging; NumberAnimation { duration: Style.quick; easing.type: Easing.OutCubic } }

        Rectangle {
            anchors.fill: parent
            radius: height / 2
            color: Theme.tint(0.19)
        }
        Rectangle {
            width: rail.position; height: parent.height
            radius: height / 2
            color: Theme.accent
        }
        // Bend the three graduations inside the lens. Displacement falls to
        // zero at its edge so a mark never jumps as the lens passes over it.
        Repeater {
            model: [0.25, 0.5, 0.75]
            delegate: Rectangle {
                required property real modelData
                readonly property real mark: rail.width * modelData
                readonly property real distance: mark - rail.position
                readonly property real gain: Style.continuousMotion
                    ? Math.max(0, 1 - Math.abs(distance) / lens.radius) : 0
                x: mark + distance * gain * 0.65 - width / 2
                anchors.verticalCenter: parent.verticalCenter
                width: Style.hairline * (1 + gain)
                height: rail.height * (0.7 + gain)
                color: distance < 0 ? Theme.withAlpha(Theme.background, 0.64) : Theme.tint(0.62)
            }
        }
        Rectangle {
            id: lens
            readonly property bool near: area.containsMouse && Math.abs(area.mouseX - rail.clearance - rail.position) < rail.clearance
            width: Style.space(level.dragging ? 28 : near || level.activeFocus ? 24 : 20)
            height: width
            radius: width / 2
            x: rail.position - radius
            anchors.verticalCenter: parent.verticalCenter
            Behavior on width { NumberAnimation { duration: Style.quick; easing.type: Easing.OutCubic } }
            color: (Style.glow && Theme.glassAllowed) ? Theme.withAlpha(Theme.surface, level.dragging ? 0.18 : 0.38) : Theme.foreground
            border.width: Style.hairline
            border.color: (Style.glow && Theme.glassAllowed) ? Theme.tint(0.85) : Theme.surface
            Rectangle {
                anchors.fill: parent; anchors.margins: Style.hairline
                radius: width / 2
                visible: (Style.glow && Theme.glassAllowed)
                gradient: Gradient {
                    GradientStop { position: 0; color: Qt.rgba(1, 1, 1, 0.78) }
                    GradientStop { position: 0.4; color: Qt.rgba(1, 1, 1, 0.08) }
                    GradientStop { position: 0.7; color: Theme.accentTint(0.12) }
                    GradientStop { position: 1; color: Theme.accentTint(0.66) }
                }
            }
        }
    }

    MouseArea {
        id: mute
        width: level.height; height: level.height
        enabled: level.iconAction
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: level.iconClicked()
    }
    MouseArea {
        id: area
        x: rail.x - rail.clearance
        width: rail.width + 2 * rail.clearance
        height: level.height
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        // Keep the grabbed point under the finger, including off-centre grabs.
        property real grabOffset: 0
        function seek(px) {
            level.set((px - rail.clearance - grabOffset) * 100 / rail.width);
        }
        onPressed: mouse => {
            const delta = mouse.x - rail.clearance - rail.position;
            grabOffset = Math.abs(delta) <= lens.radius ? delta : 0;
            if (!grabOffset) seek(mouse.x);
        }
        onPositionChanged: mouse => { if (pressed) seek(mouse.x); }
    }
    WheelHandler {
        property real acc: 0
        onWheel: event => {
            acc += event.angleDelta.y;
            while (Math.abs(acc) >= 120) { level.set(level.shown + (acc > 0 ? 5 : -5)); acc -= acc > 0 ? 120 : -120; }
        }
    }
}
