// A button that says what it does ("Run", "Undo", or the words a kata gives it). primary is the page's one prominent action.
import QtQuick
import "../Look"
import "../Parts"

AppAction {
    id: verb
    property string text: ""
    property bool small: false
    property int most: 100000                // never wider than its page: longer words end in an ellipsis
    implicitWidth: Math.min(most, word.implicitWidth + Style.space(small ? 22 : 32))
    implicitHeight: small ? Sizes.verbSmall : Sizes.verb
    accessibleName: text

    Label {
        id: word
        anchors.centerIn: parent
        width: Math.min(implicitWidth, verb.width - Style.stepItem * 2)
        text: verb.text
        font.pixelSize: verb.small ? Style.caption : Style.body
        font.weight: verb.labelWeight
        color: verb.ink
    }
}
