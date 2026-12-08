// A verb for the selected capture: its mark, what it does in words, and its key when it has one. Red only for
// the one that destroys work; a verb that cannot run says why in its place of the key.
import QtQuick
import "../Look"
import "../Parts"

Pressable {
    id: verb
    property string glyph: "shot"
    property string text: ""
    property string keys: ""             // its shortcut, said quietly at the end
    property string why: ""              // why it cannot run now
    property bool danger: false
    property bool primary: false         // the one prominent action on a sheet: the accent's capsule
    width: parent ? parent.width : implicitWidth
    implicitWidth: words.implicitWidth + Sizes.verbHeight + Style.stepBlock
    height: Sizes.verbHeight
    radius: primary ? height / 2 : Style.rowRadius
    enabled: why === ""
    accessibleName: text + (why ? ". " + why : "")
    color: primary ? (pressed ? Qt.darker(Theme.accent, 1.08) : Theme.accent)
         : pressed ? Theme.tint(Style.fillPressed) : hovered ? Theme.tint(Style.fillHover) : "transparent"
    readonly property color ink: primary ? Theme.background : danger ? Theme.danger : Theme.foreground

    Mark {
        id: mark
        visible: !verb.primary
        anchors { left: parent.left; leftMargin: Style.stepGroup; verticalCenter: parent.verticalCenter }
        glyph: verb.glyph
        size: Style.icon
        color: verb.danger ? Theme.danger : Theme.withAlpha(Theme.foreground, verb.enabled ? Style.textDim : Style.textFaint)
    }
    Label {
        id: words
        anchors {
            left: verb.primary ? undefined : mark.right
            leftMargin: Style.stepGroup
            horizontalCenter: verb.primary ? parent.horizontalCenter : undefined
            verticalCenter: parent.verticalCenter
        }
        width: verb.primary ? Math.min(implicitWidth, verb.width - Style.stepBlock * 2) : Math.min(implicitWidth, verb.width - Sizes.verbHeight - hint.implicitWidth - Style.stepBlock)
        text: verb.text
        color: Theme.withAlpha(verb.ink, verb.enabled ? 1 : Style.textFaint)
        font.pixelSize: Style.body
        // Longer words (German, French) shrink a little to fit the pane before anything is cut.
        fontSizeMode: Text.HorizontalFit
        minimumPixelSize: Style.caption
        font.weight: verb.primary ? Font.DemiBold : Font.Medium
    }
    Label {
        id: hint
        visible: !verb.primary && text !== ""
        anchors { right: parent.right; rightMargin: Style.stepGroup; verticalCenter: parent.verticalCenter }
        text: verb.why || verb.keys
        micro: true
        dim: Style.textFaint
    }
}
