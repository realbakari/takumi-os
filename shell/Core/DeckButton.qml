// A word to press in a panel: at the end of its first line (DeckHead.qml), or of a row. In ink; in the accent when it
// is what the panel waits for (asks), or when what it names is on (on).
import QtQuick
import "../Look"
import "../Parts"

Pressable {
    id: button
    property string text: ""
    property bool asks: false
    property bool on: false
    implicitWidth: word.implicitWidth + Style.stepGroup * 2
    width: implicitWidth; height: Style.deckButton; radius: height / 2
    accessibleName: text
    activeFocusOnTab: true
    color: on ? Theme.accentTint(Style.fillTileOn) : pressed ? Theme.tint(Style.fillPressed) : hovered ? Theme.tint(Style.fillRest + Style.fillHover) : Theme.tint(Style.fillRest)
    Keys.onPressed: event => { if (event.key === Qt.Key_Space || event.key === Qt.Key_Return || event.key === Qt.Key_Enter) { button.clicked(); event.accepted = true; } }
    FocusRing {}
    Label {
        id: word
        anchors.centerIn: parent
        text: button.text; font.pixelSize: Style.caption; elide: Text.ElideNone
        color: button.asks || button.on ? Theme.accent : Theme.withAlpha(Theme.foreground, Style.textDim)
    }
}
