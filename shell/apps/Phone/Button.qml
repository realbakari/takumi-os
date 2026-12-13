// A verb: a capsule with its mark and what it does in words. primary is the one prominent action of a page (the
// accent's capsule); danger is red, only for what takes something away. A verb never shows dead: where it cannot
// run, the page says why instead of showing it.
import QtQuick
import "../Look"
import "../Parts"

AppAction {
    id: verb
    property string glyph: ""
    property string text: ""
    property bool danger: false
    property bool big: false
    height: big ? Sizes.buttonBig : Sizes.button
    width: row.implicitWidth + (big ? Style.stepRegion : Style.stepBlock) * 2
    accessibleName: text
    Row {
        id: row
        anchors.centerIn: parent
        spacing: Style.stepSnug
        Icon {
            visible: verb.glyph !== ""
            anchors.verticalCenter: parent.verticalCenter
            name: verb.glyph || "cmd"
            size: Style.iconSmall
            color: verb.danger && !verb.primary ? Theme.danger : Theme.withAlpha(verb.ink, verb.primary ? 1 : Style.textDim)
        }
        Label {
            anchors.verticalCenter: parent.verticalCenter
            text: verb.text
            color: verb.danger && !verb.primary ? Theme.danger : verb.ink
            font.pixelSize: verb.big ? Style.subtitle : Style.body
            font.weight: verb.primary ? Font.DemiBold : Font.Medium
        }
    }
}
