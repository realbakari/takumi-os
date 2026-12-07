// A stroke mark, drawn as Parts/Icon draws the shell's: from Capture Studio's own few (Shapes.js) when it has the
// name, else from the shell's set (Look/Icons.js). `glyph`, not `name`, so the shell's icon check reads only its own.
import QtQuick
import QtQuick.Shapes
import "../../Look"
import "../../Look/Icons.js" as Icons
import "Shapes.js" as Shapes

Item {
    id: mark
    property string glyph: "shot"
    property int size: Style.icon
    property color color: Theme.withAlpha(Theme.foreground, Style.textDim)
    width: size; height: size

    Shape {
        width: 24; height: 24
        scale: mark.size / 24
        transformOrigin: Item.TopLeft
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: mark.color
            strokeWidth: 1.6
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            PathSvg { path: Shapes.paths[mark.glyph] || Icons.path(mark.glyph) }
        }
    }
}
