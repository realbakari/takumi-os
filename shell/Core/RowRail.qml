// The current row's rail: 2 px of the accent at the row's start, a region step shorter than the row, the same
// mark the Palette's selection carries (Open.qml's highlight). A deck's current row (DeckRow.qml) and a Palette
// row at work (ResultRow.qml, still while it works) draw it from here, so the rows of search and of settings
// speak one language.
import QtQuick
import "../Look"

Rectangle {
    x: Style.stepTight
    anchors.verticalCenter: parent ? parent.verticalCenter : undefined
    width: Style.hairline * 2
    height: parent ? Math.max(Style.body, parent.height - Style.stepRegion) : Style.body
    radius: Style.hairline
    color: Theme.accent
}
