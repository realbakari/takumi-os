// One choice among a few (a schedule, a weekday): the chosen one has the wash the Palette's current row has, and
// full ink; the others are quiet. Choosing jumps: it is done with a press, often, and nothing slides.
import QtQuick
import "../Look"
import "../Parts"

Pressable {
    id: chip
    property string text: ""
    property bool chosen: false
    width: label.implicitWidth + Style.space(24)
    height: AskStyle.chip
    radius: Math.min(height / 2, Style.buttonRadius)
    color: chosen ? Theme.tint(Style.fillCurrent) : pressed ? Theme.tint(Style.fillPressed) : hovered ? Theme.tint(Style.fillHover) : "transparent"
    border.width: Style.hairline
    border.color: Theme.tint(chosen ? Style.textFaint : Style.lineHair)
    accessibleName: chosen ? Words.tr("{name}, chosen", { name: text }) : text
    keyboard: true
    Label {
        id: label
        anchors.centerIn: parent
        text: chip.text
        font.pixelSize: Style.body
        // Through opacity, not the Label's colour, which follows a theme slowly: a choice shows at once.
        opacity: chip.chosen ? 1 : Style.textDim
    }
}
