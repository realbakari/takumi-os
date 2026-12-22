// A button that says what it does ("Restore this version", "Copy again"): a capsule with a control's outline, as
// the Core's message buttons are. picked is the one Enter presses, outlined in the accent's light.
import QtQuick
import "../Look"
import "../Parts"

Pressable {   // keys: a moment's own are Tab's, then Enter's; one of the page's own takes the keyboard where it stands
    id: button
    property string text: ""
    property bool picked: false
    property bool quiet: false               // a smaller word, for the footer and a moment's after-words
    implicitWidth: word.implicitWidth + Style.space(22)
    implicitHeight: Style.space(quiet ? 24 : 28)
    radius: Math.min(height / 2, Style.buttonRadius)   // a text button: one corner, capsules are the Core's
    raised: true
    accessibleName: text
    border.width: picked ? Style.hairline : 0
    border.color: Theme.accentTint(Style.rimLit)
    Label {
        id: word
        anchors.centerIn: parent
        text: button.text
        font.pixelSize: Style.caption
        font.weight: Font.DemiBold
        dim: button.enabled ? 1 : Style.textFaint
    }
}
