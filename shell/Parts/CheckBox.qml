// The one check box: a small square that holds a check while on. Grey, never the accent: several on at once
// must not become a row of colour, and the accent stays for what is chosen as the one. Off, a hairline that
// darkens under the pointer (hot); on, a faint wash of the ink with the check in full ink. Locked, it keeps
// its state and goes faint, and the words beside it say why. It changes at once: boxes are ticked many in a row.
import QtQuick
import "../Look"

Rectangle {
    id: box
    property bool checked: false
    property bool locked: false
    property bool hot: false               // the pointer is over its row
    width: Style.checkBox; height: width
    radius: Style.slotRadius / 2
    color: checked ? Theme.tint(Style.fillSelected) : "transparent"
    border.width: Style.hairline
    border.color: Theme.tint(locked ? Style.lineHair : hot ? Style.textDim : Style.textFaint)
    Icon {
        anchors.centerIn: parent
        visible: box.checked
        name: "check"
        size: parent.width - Style.stepTight
        color: Theme.withAlpha(Theme.foreground, box.locked ? Style.textMicro : 1)
    }
}
