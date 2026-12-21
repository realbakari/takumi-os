// A square button in the tool row, its corner the bar's less the inset: its mark, its name (and key) said after a moment's hover. The tool in hand is
// the accent's: its wash and its mark. Changing tool moves nothing: it is done many times a minute.
import QtQuick
import "../Look"
import "../Parts"

Pressable {
    id: tool
    property string glyph: "pen"
    property string words: ""        // its name, for the tip and a screen reader
    property string keys: ""         // its key, said in the tip
    property string why: ""          // why it cannot be used now
    property var tips: null          // the window's one tip
    width: Sizes.tool; height: Sizes.tool
    radius: Sizes.toolRadius
    enabled: why === ""
    accessibleName: words + (why ? ". " + why : "")
    keyboard: true
    Mark {
        anchors.centerIn: parent
        glyph: tool.glyph
        size: Style.icon
        color: tool.selected ? Theme.accent : Theme.withAlpha(Theme.foreground, tool.enabled ? Style.textDim : Style.textFaint * 0.6)
    }
    onHoveredChanged: if (tips) tips.point(hovered ? tool : null)
    onPressedChanged: if (pressed && tips) tips.point(null)
}
