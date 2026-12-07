// What a section says when it has nothing to show, or when the phone cannot do it: its mark, one line that says
// what is so, why and what to do in a short paragraph, and the one verb that helps when there is one. Centred in the
// page it fills, on a comfortable line (Sizes.line).
import QtQuick
import "../Look"
import "../Parts"

Item {
    id: why
    property string glyph: "phone"
    property string title: ""
    property string detail: ""
    property string verb: ""
    property string verbGlyph: ""
    signal act()

    Column {
        anchors.centerIn: parent
        width: Math.min(parent.width - Style.stepRegionWide * 2, Sizes.line)
        spacing: Style.stepBlock
        Icon {
            anchors.horizontalCenter: parent.horizontalCenter
            name: why.glyph
            size: Style.icon
        }
        Column {
            width: parent.width
            spacing: Style.stepSnug
            Label {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                text: why.title
                font.pixelSize: Style.title
            }
            Label {
                width: parent.width
                visible: text !== ""
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                text: why.detail
                dim: Style.textDim
                font.pixelSize: Style.body
                lineHeight: 1.15
            }
        }
        Button {
            visible: why.verb !== ""
            anchors.horizontalCenter: parent.horizontalCenter
            glyph: why.verbGlyph
            text: why.verb
            onClicked: why.act()
        }
    }
}
