// One choice among a few (a length, a phase): a number with its unit dimmer beside it, or a word. The chosen one
// takes the accent's wash; only the tint changes, nothing moves.
import QtQuick
import "../Look"
import "../Parts"

Pressable {
    id: chip
    property string number: ""
    property string unit: ""
    property string word: ""
    implicitWidth: content.implicitWidth + Style.space(26)
    implicitHeight: Sizes.chip
    radius: Math.min(height / 2, Style.buttonRadius)
    raised: !selected
    accessibleName: word !== "" ? word : number + " " + unit
    keyboard: true
    Accessible.checkable: true
    Accessible.checked: selected
    border.width: selected ? Style.hairline : 0
    border.color: Theme.accentTint(Style.rimLit)

    Row {
        id: content
        anchors.centerIn: parent
        spacing: Style.space(3)
        Label {
            id: figure
            visible: chip.number !== ""
            text: chip.number
            font.pixelSize: Style.subtitle
            elide: Text.ElideNone
        }
        Label {
            visible: chip.unit !== ""
            anchors.baseline: figure.baseline
            text: chip.unit
            font.pixelSize: Style.micro
            dim: Style.textDim
            elide: Text.ElideNone
        }
        Label {
            visible: chip.word !== ""
            text: chip.word
            elide: Text.ElideNone
        }
    }
}
