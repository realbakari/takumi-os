// The soft end of a list that runs on under something that stays: the page's own ground, fading over the list's
// edge. A page shows it only while the list goes on past that edge. low: the lower end of the list.
import QtQuick
import "../Look"

Rectangle {
    id: shade
    property bool low: false
    property color ground: Theme.background
    height: Style.fadeEdge
    gradient: Gradient {
        GradientStop { position: 0; color: shade.low ? Theme.withAlpha(shade.ground, 0) : shade.ground }
        GradientStop { position: 1; color: shade.low ? shade.ground : Theme.withAlpha(shade.ground, 0) }
    }
}
