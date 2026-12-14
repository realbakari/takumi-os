// A word you press in the calculator's bar ("Keypad", "Graph", "Clear"). lit: what it turns on is showing, so its
// word is in full ink; off, it is dimmer. No accent: the one accent on this page is the = key.
import QtQuick
import "../Look"
import "../Parts"

Pressable {
    id: act
    property string text: ""
    property bool lit: true
    implicitWidth: word.implicitWidth + Style.stepGroup * 2
    implicitHeight: Sizes.chipHeight
    radius: Math.min(height / 2, Style.buttonRadius)
    accessibleName: text
    keyboard: true

    Label {
        id: word
        anchors.centerIn: parent
        text: act.text
        elide: Text.ElideNone
        font.pixelSize: Style.caption
        dim: act.lit || act.hovered ? 1 : Style.textDim
    }
}
