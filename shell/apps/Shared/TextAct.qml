// A word you press ("New table", "Look"), in an app's bar or on its page. strong: the one thing this place is for. on: what it says is so. icon: drawn
// instead of the word, which a screen reader still says.
import QtQuick
import "../Look"
import "../Parts"

Pressable {
    id: act
    property string text: ""
    property bool strong: false
    property bool on: false
    property string icon: ""
    property int inset: Style.stepGroup
    implicitWidth: icon !== "" ? implicitHeight : word.implicitWidth + inset * 2
    implicitHeight: Style.space(34)
    accessibleName: text
    keyboard: true
    selected: on
    radius: Style.buttonRadius
    opacity: enabled ? 1 : Style.textFaint
    color: pressed ? Theme.tint(Style.fillPressed) : hovered ? Theme.tint(Style.fillHover) : strong || on ? Theme.accentTint(Style.fillSelected) : "transparent"

    Label {
        id: word
        anchors.centerIn: parent
        visible: act.icon === ""
        text: act.text
        elide: Text.ElideNone
        font.weight: act.strong ? Font.DemiBold : Font.Medium
        color: act.strong && Theme.mode !== "light" ? Theme.accent : Theme.foreground
    }
    Icon { anchors.centerIn: parent; visible: act.icon !== ""; name: act.icon || "more"; color: Theme.foreground }
}
