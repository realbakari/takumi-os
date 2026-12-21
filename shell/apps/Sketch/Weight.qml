// The width in hand: a dot as large as the line it draws, fine, medium or bold; with Words in hand, the words' size.
// A press takes the next one round, and [ and ] step through them. It changes size at once: it is pressed many times
// a minute, and nothing moves for it.
import QtQuick
import "../Look"
import "../Parts"

Pressable {
    id: weight
    property var model
    property var tips: null
    readonly property bool sizing: model.tool === "text"
    // For the tip, as Tool has them.
    readonly property string words: sizing ? model.sizeNames[model.weight] : model.weightNames[model.weight]
    readonly property string keys: "[ ]"  // words: key names stay as printed on the keys
    width: Sizes.tool; height: Sizes.tool
    radius: Sizes.toolRadius
    accessibleName: words
    keyboard: true
    color: pressed ? Theme.tint(Style.fillPressed) : hovered ? Theme.tint(Style.fillHover) : "transparent"
    Rectangle {
        anchors.centerIn: parent
        width: Sizes.weightDots[weight.model.weight]; height: width; radius: width / 2
        color: Theme.withAlpha(Theme.foreground, Style.textDim)
    }
    onClicked: model.setWeight((model.weight + 1) % 3)
    onHoveredChanged: if (tips) tips.point(hovered ? weight : null)
    onPressedChanged: if (pressed && tips) tips.point(null)
}
