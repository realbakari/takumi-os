// A word you press. strong: the one thing this place is for. danger: it takes something away. The Tab key
// reaches it, and Space or Return presses it.
import QtQuick
import "../Look"
import "../Parts"

AppAction {
    id: act
    property string text: ""
    property bool strong: false
    property bool danger: false
    implicitWidth: word.implicitWidth + Style.stepGroup * 2
    implicitHeight: Sizes.buttonHeight
    accessibleName: text

    primary: strong && !danger
    flat: !primary
    Label {
        id: word
        anchors.centerIn: parent
        text: act.text
        color: act.danger ? Theme.danger : act.ink
        font.pixelSize: Style.body
        font.weight: act.strong ? Font.DemiBold : Font.Medium
    }
}
