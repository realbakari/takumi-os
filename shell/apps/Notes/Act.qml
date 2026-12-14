// A word you press ("New note", "Pin", "Take out"). strong: the one thing this place is for. danger: it takes
// something away, and only its word is red.
import QtQuick
import "../Look"
import "../Parts"

Pressable {
    id: act
    property string text: ""
    property bool strong: false
    property bool danger: false
    property int inset: Style.stepGroup
    implicitWidth: word.implicitWidth + inset * 2
    implicitHeight: Sizes.act
    accessibleName: text
    keyboard: true
    opacity: enabled ? 1 : Style.textFaint
    color: pressed ? Theme.tint(Style.fillPressed) : hovered ? Theme.tint(Style.fillHover) : strong ? Theme.accentTint(Style.fillSelected) : "transparent"

    Label {
        id: word
        anchors.centerIn: parent
        text: act.text
        elide: Text.ElideNone
        font.weight: act.strong ? Font.DemiBold : Font.Medium
        color: act.danger ? Theme.dangerText : act.strong && Theme.mode !== "light" ? Theme.accent : Theme.foreground
    }
}
