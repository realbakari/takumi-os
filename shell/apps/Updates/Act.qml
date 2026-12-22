// A word you press (Parts/AppAction.qml underneath: Enter or Space presses it).
import QtQuick
import "../Look"
import "../Parts"

AppAction {
    id: act
    property string words: ""
    property int pad: Style.stepBlock
    width: label.implicitWidth + pad * 2
    height: Sizes.act
    accessibleName: words
    Label { id: label; anchors.centerIn: parent; text: act.words; font.pixelSize: Style.body; font.weight: act.labelWeight; color: act.ink }
}
