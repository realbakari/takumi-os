// A row of the terminal's menus: what it does, what it means in a second line, and its keys at the right.
import QtQuick
import "../Look"
import "../Parts"

Pressable {
    id: row
    property string words: ""
    property string meaning: ""
    property string keys: ""
    keyboard: true
    accessibleName: words
    width: parent ? parent.width : implicitWidth
    implicitWidth: Math.max(wordsLabel.implicitWidth, meaningLabel.implicitWidth) + keysLabel.implicitWidth + Style.stepBlock * 2 + Style.stepGroup
    height: column.implicitHeight + Style.stepGroup * 2
    radius: Style.slotRadius
    Column {
        id: column
        anchors { left: parent.left; right: keysLabel.left; leftMargin: Style.stepGroup; rightMargin: Style.stepGroup; verticalCenter: parent.verticalCenter }
        spacing: Style.stepHair
        Label { id: wordsLabel; width: parent.width; elide: Text.ElideRight; text: row.words }
        Label { id: meaningLabel; width: parent.width; wrapMode: Text.WordWrap; text: row.meaning; visible: text !== ""; font.pixelSize: Style.caption; dim: Style.textDim }
    }
    Text {
        textFormat: Text.PlainText   // what programs and folders say is never read as markup
        id: keysLabel
        anchors { right: parent.right; rightMargin: Style.stepGroup; top: parent.top; topMargin: Style.stepGroup + Style.stepHair }
        text: row.keys
        font.family: Style.monoFamily; font.pixelSize: Style.micro
        color: Theme.withAlpha(Theme.foreground, Style.textFaint)
    }
}
