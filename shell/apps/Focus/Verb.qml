// A button that says what it does ("Start 50 min", "Pause", "Keep it"). primary is the one prominent action on a
// page, filled with the accent; danger is only for removing something you made, and then only its word is red.
import QtQuick
import "../Look"
import "../Parts"

Pressable {
    id: verb
    property string text: ""
    property bool primary: false
    property bool danger: false
    property bool small: false
    implicitWidth: word.implicitWidth + Style.space(small ? 22 : 32)
    implicitHeight: small ? Sizes.verbSmall : Sizes.verb
    radius: height / 2
    raised: !primary
    accessibleName: text
    opacity: enabled ? 1 : Style.textFaint
    Behavior on opacity { NumberAnimation { duration: Style.fade } }
    color: primary ? (pressed ? Qt.darker(Theme.accent, 1.12) : hovered ? Qt.lighter(Theme.accent, 1.06) : Theme.accent)
         : pressed ? Theme.tint(Style.fillPressed) : hovered ? Theme.tint(Style.fillHover) : Theme.tint(Style.fillTile)

    Label {
        id: word
        anchors.centerIn: parent
        text: verb.text
        font.pixelSize: verb.small ? Style.caption : Style.body
        font.weight: Font.DemiBold
        color: verb.primary ? Theme.background : verb.danger ? Theme.danger : Theme.foreground
        elide: Text.ElideNone
    }
}
