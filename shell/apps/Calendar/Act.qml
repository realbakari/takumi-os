// A word you press. strong: the one thing this place is for. danger: it takes something away. The Tab key
// reaches it, and Space or Return presses it.
import QtQuick
import "../Look"
import "../Parts"

Pressable {
    id: act
    property string text: ""
    property bool strong: false
    property bool danger: false
    implicitWidth: word.implicitWidth + Style.stepGroup * 2
    implicitHeight: Sizes.buttonHeight
    accessibleName: text
    activeFocusOnTab: true
    opacity: enabled ? 1 : Style.textFaint
    color: pressed ? Theme.tint(Style.fillPressed) : hovered ? Theme.tint(Style.fillHover) : (strong ? Theme.accentTint(Style.fillSelected) : "transparent")
    border.width: activeFocus ? Style.hairline : 0
    border.color: Theme.accent
    Keys.onSpacePressed: act.clicked()
    Keys.onReturnPressed: act.clicked()
    Keys.onEnterPressed: act.clicked()

    Text {
        id: word
        anchors.centerIn: parent
        text: act.text
        color: act.danger ? Theme.danger : (act.strong ? Theme.accent : Theme.foreground)
        font.family: Style.uiFamily
        font.pixelSize: Style.body
        font.weight: act.strong ? Font.Medium : Font.Normal
    }
}
