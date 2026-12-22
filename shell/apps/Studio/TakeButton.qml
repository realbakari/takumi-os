// The end of a sentence that starts a capture (TakeTray.qml): its mark and one word. What it does is said whole to a
// screen reader (accessibleName: "Take the screen"). Its corner sits inside its tray's.
import QtQuick
import "../Look"
import "../Parts"

Pressable {
    id: take
    property string glyph: "shot"
    property string text: ""
    height: Sizes.takeHeight - Style.stepTight * 2
    width: row.implicitWidth + Style.stepItem * 2
    radius: Style.buttonRadius - Style.stepTight
    keyboard: true
    Row {
        id: row
        anchors.centerIn: parent
        spacing: Style.stepSnug
        Mark { anchors.verticalCenter: parent.verticalCenter; glyph: take.glyph; size: Style.iconSmall }
        Label { anchors.verticalCenter: parent.verticalCenter; text: take.text; font.pixelSize: Style.body; elide: Text.ElideNone }
    }
}
