// A verb: a capsule with its mark and what it does in words. primary is the one prominent action of a page (the
// accent's capsule); danger is red, only for what takes something away. A verb never shows dead: where it cannot
// run, the page says why instead of showing it.
import QtQuick
import "../Look"
import "../Parts"

Pressable {
    id: verb
    property string glyph: ""
    property string text: ""
    property bool primary: false
    property bool danger: false
    property bool big: false
    raised: !primary
    height: big ? Sizes.buttonBig : Sizes.button
    width: row.implicitWidth + (big ? Style.stepRegion : Style.stepBlock) * 2
    radius: height / 2
    accessibleName: text
    activeFocusOnTab: true
    Keys.onReturnPressed: clicked()
    Keys.onEnterPressed: clicked()
    Keys.onSpacePressed: clicked()
    border.width: activeFocus ? Sizes.ring : 0
    border.color: primary ? Theme.foreground : Theme.accent
    color: primary ? (pressed ? Qt.darker(Theme.accent, 1.08) : hovered ? Qt.lighter(Theme.accent, 1.04) : Theme.accent)
         : pressed ? Theme.tint(Style.fillPressed) : hovered ? Theme.tint(Style.fillHover) : "transparent"
    readonly property color ink: primary ? Theme.background : danger ? Theme.danger : Theme.foreground
    Row {
        id: row
        anchors.centerIn: parent
        spacing: Style.stepSnug
        Icon {
            visible: verb.glyph !== ""
            anchors.verticalCenter: parent.verticalCenter
            name: verb.glyph || "cmd"
            size: Style.iconSmall
            color: verb.primary ? Theme.background : verb.danger ? Theme.danger : Theme.withAlpha(Theme.foreground, Style.textDim)
        }
        Label {
            anchors.verticalCenter: parent.verticalCenter
            text: verb.text
            color: verb.ink
            font.pixelSize: verb.big ? Style.subtitle : Style.body
            font.weight: verb.primary ? Font.DemiBold : Font.Medium
        }
    }
}
