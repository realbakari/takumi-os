// A word you press in the terminal's bands (Parts/AppAction.qml underneath: Enter or Space presses it).
import QtQuick
import "../Look"
import "../Parts"

AppAction {
    id: act
    property string words: ""
    width: label.implicitWidth + Style.stepGroup * 2
    height: Sizes.act
    accessibleName: words
    Label { id: label; anchors.centerIn: parent; text: act.words; font.pixelSize: Style.caption; color: act.ink }
}
