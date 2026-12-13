// A button that says what it does ("Start 50 min", "Pause", "Keep it"). primary is the one prominent action on a
// page, filled with the accent; danger is only for removing something you made, and then only its word is red.
import QtQuick
import "../Look"
import "../Parts"

AppAction {
    id: verb
    property string text: ""
    property bool danger: false
    property bool small: false
    implicitWidth: word.implicitWidth + Style.space(small ? 22 : 32)
    implicitHeight: small ? Sizes.verbSmall : Sizes.verb
    accessibleName: text

    Label {
        id: word
        anchors.centerIn: parent
        text: verb.text
        font.pixelSize: verb.small ? Style.caption : Style.body
        font.weight: verb.primary ? Font.DemiBold : Font.Medium
        color: verb.danger && !verb.primary ? Theme.danger : verb.ink
        elide: Text.ElideNone
    }
}
