// A button that says what it does ("Free up space", "Back up now"): its mark and its words. primary is the one
// prominent action in the window, the accent's capsule; other actions have a quiet outline.
// A verb that cannot run says why in its place.
import QtQuick
import "../Look"
import "../Parts"

AppAction {
    id: verb
    property string glyph: ""
    property real turn: 0                // the mark turned: 180 makes the chevron point back
    property string text: ""
    property string why: ""              // why it cannot run now
    implicitWidth: row.implicitWidth + Style.stepBlock * 2
    implicitHeight: Sizes.verb
    enabled: why === ""
    accessibleName: text + (why ? ". " + why : "")

    Row {
        id: row
        anchors.centerIn: parent
        spacing: Style.stepItem
        Mark {
            visible: verb.glyph !== ""
            anchors.verticalCenter: parent.verticalCenter
            glyph: verb.glyph
            rotation: verb.turn
            size: Style.iconSmall
            color: Theme.withAlpha(verb.ink, verb.primary ? 1 : Style.textDim)
        }
        Label {
            anchors.verticalCenter: parent.verticalCenter
            text: verb.why !== "" ? verb.text + " · " + verb.why : verb.text
            color: verb.ink
            font.pixelSize: Style.body
            font.weight: verb.labelWeight
        }
    }
}
