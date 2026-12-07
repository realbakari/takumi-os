// A button that says what it does ("Free up space", "Back up now"): its mark and its words. primary is the one
// prominent action in the window, the accent's capsule; every other verb is a quiet capsule with a control's outline.
// A verb that cannot run says why in its place.
import QtQuick
import "../Look"
import "../Parts"

Pressable {
    id: verb
    property string glyph: ""
    property string text: ""
    property string why: ""              // why it cannot run now
    property bool primary: false
    implicitWidth: row.implicitWidth + Style.stepBlock * 2
    implicitHeight: Sizes.verb
    radius: height / 2
    raised: !primary
    enabled: why === ""
    accessibleName: text + (why ? ". " + why : "")
    color: primary ? (pressed ? Qt.darker(Theme.accent, 1.08) : hovered ? Qt.lighter(Theme.accent, 1.04) : Theme.accent)
         : pressed ? Theme.tint(Style.fillPressed) : hovered ? Theme.tint(Style.fillHover) : "transparent"
    readonly property color ink: primary ? Theme.background : Theme.foreground

    Row {
        id: row
        anchors.centerIn: parent
        spacing: Style.stepItem
        Mark {
            visible: verb.glyph !== ""
            anchors.verticalCenter: parent.verticalCenter
            glyph: verb.glyph
            size: Style.iconSmall
            color: Theme.withAlpha(verb.ink, verb.primary ? 1 : (verb.enabled ? Style.textDim : Style.textFaint))
        }
        Label {
            anchors.verticalCenter: parent.verticalCenter
            text: verb.why !== "" ? verb.text + " · " + verb.why : verb.text
            color: Theme.withAlpha(verb.ink, verb.enabled ? 1 : Style.textFaint)
            font.pixelSize: Style.body
            font.weight: verb.primary ? Font.DemiBold : Font.Medium
        }
    }
}
