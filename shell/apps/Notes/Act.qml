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
    implicitWidth: word.implicitWidth + Style.stepGroup * 2
    implicitHeight: Sizes.act
    accessibleName: text
    opacity: enabled ? 1 : Style.textFaint
    color: pressed ? Theme.tint(Style.fillPressed) : hovered ? Theme.tint(Style.fillHover) : strong ? Theme.accentTint(Style.fillSelected) : "transparent"

    Label {
        id: word
        anchors.centerIn: parent
        text: act.text
        elide: Text.ElideNone
        color: act.danger ? Theme.danger : act.strong ? Theme.accent : Theme.foreground
    }
}
