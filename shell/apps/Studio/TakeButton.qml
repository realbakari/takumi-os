// A button that starts a new capture: a raised capsule with its mark and its verb. Quiet at rest, so the
// library under it stays the subject.
import QtQuick
import "../../Look"
import "../../Parts"

Pressable {
    id: take
    property string glyph: "shot"
    property string text: ""
    raised: true
    height: Sizes.takeHeight
    width: row.implicitWidth + Style.stepBlock * 2
    radius: height / 2
    accessibleName: text
    Row {
        id: row
        anchors.centerIn: parent
        spacing: Style.stepSnug
        Mark { anchors.verticalCenter: parent.verticalCenter; glyph: take.glyph; size: Style.iconSmall }
        Label { anchors.verticalCenter: parent.verticalCenter; text: take.text; font.pixelSize: Style.body }
    }
}
