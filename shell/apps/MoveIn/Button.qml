// A button in Move in: the accent's capsule for the page's one prominent action, a quiet word for the rest.
// Every one is a verb ("Connect", "Bring 41 GB", "Open Files").
import QtQuick
import "../Look"
import "../Parts"

AppAction {
    id: button
    property string text: ""
    flat: !primary
    property bool small: false            // inside a row: a little lower
    readonly property real implicitText: label.implicitWidth
    width: label.implicitWidth + Style.space(primary ? 40 : 24)
    height: small ? Style.rowHeightCompact - Style.stepItem : Style.setupButton
    accessibleName: text
    Label {
        id: label
        anchors.centerIn: parent
        text: button.text
        color: button.ink
        font.pixelSize: button.small ? Style.body : Style.subtitle
        font.weight: button.labelWeight
    }
}
