// App commands share a keyboard contract. Lists, the Core and tools with
// their own navigation stay on Pressable and keep their own key handling.
import QtQuick
import "../Look"

Pressable {
    id: action
    property bool primary: false
    property bool flat: false
    property int heldKey: 0
    readonly property bool down: pressed || heldKey !== 0
    activeFocusOnTab: true
    scale: down ? Style.press : 1
    radius: height / 2
    raised: !flat && !primary && enabled
    opacity: enabled ? 1 : Style.textFaint
    Behavior on opacity { NumberAnimation { duration: Style.fade } }

    color: primary && enabled ? (down ? Qt.darker(Theme.accent, 1.09) : hovered ? Qt.lighter(Theme.accent, 1.04) : Theme.accent)
         : down ? Theme.tint(Style.fillPressed) : hovered ? Theme.tint(Style.fillHover)
         : flat ? "transparent" : Theme.tint(Style.fillTile)
    readonly property color ink: primary && enabled ? Theme.background : Theme.foreground
    // A filled action catches light along the same edge as a raised one.
    Rectangle {
        anchors.fill: parent
        radius: action.radius
        visible: action.primary && action.enabled
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.rgba(1, 1, 1, action.down ? 0 : 0.17) }
            GradientStop { position: 0.55; color: Qt.rgba(1, 1, 1, 0) }
            GradientStop { position: 1; color: Qt.rgba(0, 0, 0, action.down ? 0 : 0.06) }
        }
    }
    // Keep the ring inside the hit area so clipping a scrolling row cannot cut it off.
    Rectangle {
        anchors.fill: parent
        radius: action.radius
        visible: action.activeFocus && action.enabled
        color: "transparent"
        border.width: Style.stepHair
        border.color: action.primary ? Theme.background : Theme.accent
        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            visible: action.primary
            color: "transparent"
            border.width: Style.hairline
            border.color: Theme.foreground
        }
    }

    function activationKey(key) {
        return key === Qt.Key_Space || key === Qt.Key_Return || key === Qt.Key_Enter;
    }
    Keys.onPressed: event => {
        if (!activationKey(event.key) || (event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))) return;
        event.accepted = true;
        if (!event.isAutoRepeat && !heldKey && !pressed) heldKey = event.key;
    }
    Keys.onReleased: event => {
        if (!activationKey(event.key) || event.key !== heldKey) return;
        event.accepted = true;
        if (event.isAutoRepeat) return;
        heldKey = 0;
        if (activeFocus && enabled && visible && !pressed) clicked();
    }
    onActiveFocusChanged: if (!activeFocus) heldKey = 0
    onEnabledChanged: if (!enabled) heldKey = 0
    onVisibleChanged: if (!visible) heldKey = 0
    onPressedChanged: if (pressed) heldKey = 0
}
