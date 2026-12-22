// A soft shade of the ground behind words that stand on a picture: as deep as asked where the words are, and eased to
// nothing around them, so no edge of it is ever seen. Give it the words' own place and size.
import QtQuick
import "../Look"

Item {
    id: shade
    property real depth: 0                  // how much of the ground lies over the picture behind the words, 0 to 1
    property int feather: Style.space(96)   // how far around them it takes to go
    Canvas {
        id: veil
        readonly property int coarse: 8     // drawn this much smaller and stretched: there is no detail in it to lose
        readonly property color ground: Theme.background
        visible: opacity > 0
        opacity: shade.depth
        Behavior on opacity { NumberAnimation { duration: Style.calmFade } }
        x: -shade.feather; y: -shade.feather
        width: Math.ceil((shade.width + 2 * shade.feather) / coarse); height: Math.ceil((shade.height + 2 * shade.feather) / coarse)
        scale: coarse; transformOrigin: Item.TopLeft
        smooth: true
        onGroundChanged: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onVisibleChanged: if (visible) requestPaint()
        onPaint: {
            const c = getContext("2d");
            c.reset();
            // Down one way, then the other way over what is there: the two eased falls multiply, and the corners are round.
            const fall = (g, edge) => {
                for (let i = 0; i <= 8; i++) {
                    const t = i / 8, k = Theme.withAlpha(ground, t * t * t * (t * (6 * t - 15) + 10));
                    g.addColorStop(t * edge, k); g.addColorStop(1 - t * edge, k);
                }
                return g;
            };
            c.fillStyle = fall(c.createLinearGradient(0, 0, width, 0), Math.min(0.5, shade.feather / coarse / width));
            c.fillRect(0, 0, width, height);
            c.globalCompositeOperation = "destination-in";
            c.fillStyle = fall(c.createLinearGradient(0, 0, 0, height), Math.min(0.5, shade.feather / coarse / height));
            c.fillRect(0, 0, width, height);
        }
    }
}
