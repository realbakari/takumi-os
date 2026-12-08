// A small piece of chrome floating over the paper: the theme's surface, a hairline and a low shadow, shaped like the
// Core at rest. It holds a row of tools, sized to them; the paper stays the subject.
import QtQuick
import "../Look"
import "../Parts"

Item {
    id: capsule
    default property alias content: row.data
    property alias spacing: row.spacing
    width: row.implicitWidth + Sizes.inset * 2
    height: Sizes.bar

    Elevation { anchors.fill: parent; level: 8; radius: height / 2 }
    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: Theme.surface
        border.width: Style.hairline
        border.color: Theme.tint(Style.lineHair)
    }
    Row {
        id: row
        anchors.centerIn: parent
        spacing: Style.stepHair
    }
}
