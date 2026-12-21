// An ink to draw with: its dot, and a ring round the one in hand. The ink is the sketch's, so the dot is its colour,
// set on a rim of the paper it is drawn on: black reads as black ink on a dark surface too, not as a hole. The ring is
// the accent, as anything chosen is.
import QtQuick
import "../Look"
import "../Parts"

Pressable {
    id: swatch
    property color ink: "black"
    property string words: ""
    property string keys: ""
    property var tips: null
    width: Sizes.tool; height: Sizes.tool
    radius: Sizes.toolRadius
    accessibleName: Words.tr("{name} ink", { name: words })
    keyboard: true
    color: pressed ? Theme.tint(Style.fillPressed) : hovered ? Theme.tint(Style.fillHover) : "transparent"
    Rectangle {
        anchors.centerIn: parent
        width: Sizes.swatch + (Sizes.ring + Style.stepHair) * 2; height: width; radius: width / 2
        color: "transparent"
        border.width: Sizes.ring
        border.color: swatch.selected ? Theme.accent : "transparent"
    }
    Rectangle {
        anchors.centerIn: parent
        width: Sizes.swatch; height: width; radius: width / 2
        color: Theme.codePaper
        // The paper's rim on a light surface still has an edge.
        border.width: Style.hairline
        border.color: Theme.tint(Style.lineHair * 2)
        Rectangle {
            anchors.centerIn: parent
            width: parent.width - Style.stepHair * 2; height: width; radius: width / 2
            color: swatch.ink
        }
    }
    onHoveredChanged: if (tips) tips.point(hovered ? swatch : null)
    onPressedChanged: if (pressed && tips) tips.point(null)
}
