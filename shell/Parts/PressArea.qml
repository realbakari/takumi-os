// A thing that can be pressed and asked about: a left press is MouseArea's own clicked; the right button, or a
// finger held on it, asks what else it can do (asked, where the pointer was). A finger has no right button, and a
// slow press with a mouse is still a press. held: the finger that asked; its lift presses nothing.
import QtQuick

MouseArea {
    id: area
    property bool finger: false              // the press that is on, or was last, came from the screen
    signal asked(real x, real y)
    acceptedButtons: Qt.LeftButton | Qt.RightButton
    onPressed: mouse => finger = mouse.source !== Qt.MouseEventNotSynthesized
    onPressAndHold: mouse => { if (finger) asked(mouse.x, mouse.y); else mouse.accepted = false; }
    onClicked: mouse => { if (mouse.button === Qt.RightButton) asked(mouse.x, mouse.y); }
}
