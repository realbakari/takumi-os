// What to capture next, said as a sentence you press the end of: Take · Screen, Area, Window; Record · Screen, Me;
// Copy · Text. One quiet ground for each verb, so seven buttons read as three things to do and the library under
// them stays the subject.
import QtQuick
import "../Look"
import "../Parts"

Rectangle {
    id: tray
    property string verb: ""
    default property alias ends: row.data
    height: Sizes.takeHeight
    width: row.implicitWidth + Style.stepTight * 2
    radius: Style.buttonRadius
    color: Theme.tint(Style.fillField)
    Row {
        id: row
        anchors.centerIn: parent
        spacing: Style.stepHair
        Label {
            height: Sizes.takeHeight - Style.stepTight * 2
            leftPadding: Style.stepItem
            rightPadding: Style.stepTight
            verticalAlignment: Text.AlignVCenter
            text: tray.verb
            dim: Style.textDim
            elide: Text.ElideNone
        }
    }
}
