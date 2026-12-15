// A stroke icon from Look/Icons.js, drawn on its 24 grid and scaled to `size`.
import QtQuick
import QtQuick.Shapes
import "../Look"
import "../Look/Icons.js" as Icons

Item {
    id: icon
    property string name: "cmd"
    property int size: Style.icon
    property color color: Theme.withAlpha(Theme.foreground, Style.textDim)
    width: size; height: size
    // Qt's software renderer paints a Shape past the clip of a scrolled list (the Palette, Earlier, Clock): with
    // no GPU the icon is drawn into a layer, an image the clip holds, at its own size so it stays sharp.
    // GeometryRenderer escapes the clip the same way, so the layer is the fix (docs/shell.md, Motion).
    layer.enabled: GraphicsInfo.api === GraphicsInfo.Software
    layer.smooth: true

    Shape {
        width: 24; height: 24
        scale: icon.size / 24
        transformOrigin: Item.TopLeft
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: icon.color
            // 1.6 on the 24 grid, never thinner than 1.25 px as drawn (Icons.stroke): at 15 and 18 px a glyph is as
            // heavy as the words beside it instead of fading to a hairline.
            strokeWidth: Icons.stroke(icon.name, icon.size)
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            PathSvg { path: Icons.path(icon.name) }
        }
    }
}
