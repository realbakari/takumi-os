// A button that says what it does ("Run", "Undo", or the words a kata gives it). primary is the page's one prominent action.
import QtQuick
import "../Look"
import "../Parts"

AppAction {
    id: verb
    property string text: ""
    property bool small: false
    property int most: 100000
    implicitWidth: Math.min(most, word.implicitWidth + Style.space(small ? 22 : 32))
    // Toolbar actions stay in their band. Page actions, particularly irreversible confirmations,
    // must show their whole meaning even in the narrowest window.
    implicitHeight: small ? Sizes.verbSmall : Math.max(Sizes.verb, word.implicitHeight + Style.stepBlock)
    accessibleName: text

    Label {
        id: word
        anchors.centerIn: parent
        width: Math.min(implicitWidth, Math.max(0, verb.width - Style.stepItem * 2))
        wrapMode: verb.small ? Text.NoWrap : Text.Wrap
        elide: verb.small ? Text.ElideRight : Text.ElideNone
        text: verb.text
        font.pixelSize: verb.small ? Style.caption : Style.body
        font.weight: verb.labelWeight
        color: verb.ink
    }
}
