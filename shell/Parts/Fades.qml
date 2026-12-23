// The soft ends of a page or a list that goes on past its room: a row cut through would look like the end of it. The one
// way for all of them, Fades { view: list }, inside the view or beside it; one that runs across has them left and
// right. A page moved another way (Travel.qml) says how far it goes on at either end: above, below.
import QtQuick
import "../Look"

Item {
    id: fades
    property Item view: null
    property color ground: Theme.background                 // what the view stands on
    readonly property bool across: view !== null && (view.orientation === ListView.Horizontal || view.flickableDirection === Flickable.HorizontalFlick)
    property real above: !view ? 0 : across ? view.contentX - view.originX + view.leftMargin : view.contentY - view.originY + view.topMargin
    property real below: !view ? 0 : across ? view.originX + view.contentWidth + view.rightMargin - view.width - view.contentX
                                            : view.originY + view.contentHeight + view.bottomMargin - view.height - view.contentY
    parent: view                             // over the view itself: a column that holds it is not told of them
    width: view ? view.width : 0; height: view ? view.height : 0
    z: 1
    EdgeShade {
        across: fades.across; ground: fades.ground; beyond: fades.above
        width: across ? Style.fadeEdge : fades.width; height: across ? fades.height : Style.fadeEdge
    }
    EdgeShade {
        low: true; across: fades.across; ground: fades.ground; beyond: fades.below
        x: fades.width - width; y: fades.height - height
        width: across ? Style.fadeEdge : fades.width; height: across ? fades.height : Style.fadeEdge
    }
}
