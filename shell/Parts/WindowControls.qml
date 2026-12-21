// The one set of window controls, for Takumi's own windows (Shared/AppWindow.qml) and a floating window's handle
// (Core/Handle.qml): minimise, fill the screen (or back to its size) and close, in that order, close last. Each is
// a mark in ink on no colour, dim at rest and full under the pointer with the hover's fill: no red, yellow or green,
// since none of them fails or waits on you, and closing loses nothing (drafts are kept). A press gives, as every
// press does. hinted says the words of the control under the pointer (the handle's reading shows them), and "" as
// it leaves; if fill's words change under the pointer, the new ones are said at once.
import QtQuick
import "../Look"

Row {
    id: controls
    property bool filled: false
    property int size: Style.space(30)
    signal minimise()
    signal fill()
    signal close()
    signal hinted(string words)
    spacing: Style.stepHair

    Repeater {
        model: [
            { glyph: "minus", word: Words.tr("Minimise"), act: "minimise" },
            { glyph: controls.filled ? "unfill" : "fill", word: controls.filled ? Words.tr("Back to its size") : Words.tr("Fill the screen"), act: "fill" },
            { glyph: "cross", word: Words.tr("Close window"), act: "close" }
        ]
        delegate: Pressable {
            id: control
            required property var modelData
            anchors.verticalCenter: parent ? parent.verticalCenter : undefined
            width: controls.size; height: width
            radius: height / 2
            accessibleName: modelData.word
            readonly property string word: modelData.word
            onWordChanged: if (hovered) controls.hinted(word)
            onHoveredChanged: controls.hinted(hovered ? word : "")
            onClicked: modelData.act === "minimise" ? controls.minimise() : modelData.act === "fill" ? controls.fill() : controls.close()
            Icon {
                anchors.centerIn: parent
                name: control.modelData.glyph
                size: Style.iconSmall
                color: Theme.withAlpha(Theme.foreground, control.hovered || control.pressed ? 1 : Style.textDim)
                Behavior on color { ColorAnimation { duration: Style.recolor } }
            }
        }
    }
}
