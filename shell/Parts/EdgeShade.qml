// One soft end of what goes on past its room: the ground it stands on, fading over the last of what shows. It comes as
// the view moves away from that end, so nothing pops in. Fades.qml draws them; nothing else does.
import QtQuick
import "../Look"

Rectangle {
    id: shade
    property bool low: false                 // the lower end, or the right one
    property bool across: false              // of a row that runs across
    property real beyond: 0                  // how far it goes on past this end
    property color ground: Theme.background
    visible: beyond > 1
    opacity: Math.min(1, beyond / Style.fadeEdge)
    gradient: Gradient {
        orientation: shade.across ? Gradient.Horizontal : Gradient.Vertical
        GradientStop { position: 0; color: shade.low ? Theme.withAlpha(shade.ground, 0) : shade.ground }
        GradientStop { position: 1; color: shade.low ? shade.ground : Theme.withAlpha(shade.ground, 0) }
    }
}
