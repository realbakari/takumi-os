// App commands share a keyboard contract. Lists, the Core and tools with
// their own navigation stay on Pressable and keep their own key handling.
import QtQuick
import "../Look"

Pressable {
    id: action
    property bool primary: false
    property bool flat: false
    // It takes something away (remove, replace): red words and a red hairline. Filled red, with primary, only
    // for a final act that cannot be taken back (erase a disk); one that can be undone stays quiet.
    property bool danger: false
    property int heldKey: 0
    readonly property bool down: pressed || heldKey !== 0
    activeFocusOnTab: true
    scale: down ? Style.press : 1
    // One corner for every text button; capsules are the Core's alone.
    radius: Math.min(height / 2, Style.buttonRadius)
    // Keep the primary verb prominent. Secondary actions have a single
    // quiet edge instead of a raised surface inside another surface.
    readonly property int labelWeight: primary ? Font.DemiBold : Font.Normal
    border.width: !flat && !primary && enabled ? Style.hairline : 0
    border.color: danger ? Theme.withAlpha(Theme.danger, 0.55) : selected ? Theme.accentTint(Style.rimLit) : Theme.tint(Style.lineHair)
    opacity: enabled ? 1 : Style.textFaint
    Behavior on opacity { NumberAnimation { duration: Style.fade } }

    readonly property color fill: danger ? Theme.danger : Theme.accent
    color: primary && enabled ? (down ? Qt.darker(fill, 1.09) : hovered ? Qt.lighter(fill, 1.04) : fill)
         : down ? Theme.tint(Style.fillPressed)
         : !flat && selected ? Theme.accentTint(Style.fillTileOn)
         : hovered ? Theme.tint(flat ? Style.fillHover : Style.fillCurrent)
         : flat ? "transparent" : Theme.tint(Style.fillTile)
    // Text on the fill reads at 4.5:1 in every theme (Theme.accentInk, Theme.dangerInk).
    readonly property color ink: primary && enabled ? (danger ? Theme.dangerInk : Theme.accentInk)
                               : danger && enabled ? Theme.dangerText : Theme.foreground
    FocusRing {}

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
