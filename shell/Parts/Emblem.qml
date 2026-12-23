// The emblem: 匠, takumi, the artisan, in the surface colour on a tile of the accent. One shape at every
// size: the Core's corner and the field. The start and restart screen wears it quietly (a glass tile, the glyph in
// ink, a hairline `rim`), so the line under it is what speaks there (Parts/Arrival.qml).
import QtQuick
import "../Look"

Item {
    id: emblem
    property int size: Style.emblemSmall
    property color tile: Theme.accent
    property color ink: Theme.accentInk
    property color rim: "transparent"      // a hairline round the tile; none unless asked for
    property real rimWidth: Style.hairline
    property int retint: Style.retint      // how long a change of colour takes
    property real glyph: Style.emblemGlyph // the glyph's height as a share of the tile
    width: size; height: size

    Rectangle {
        anchors.fill: parent
        radius: emblem.size * Style.emblemRadius
        color: emblem.tile
        border.width: emblem.rim.a > 0 ? emblem.rimWidth : 0
        border.color: emblem.rim
        Behavior on color { ColorAnimation { duration: emblem.retint } }
    }
    Text {
        anchors.centerIn: parent
        anchors.verticalCenterOffset: -emblem.size * 0.02
        text: "匠"
        color: emblem.ink
        font.family: Style.cjkFamily
        font.pixelSize: emblem.size * emblem.glyph
        font.weight: Font.Black
        renderType: Text.NativeRendering
        Behavior on color { ColorAnimation { duration: emblem.retint } }
    }
}
