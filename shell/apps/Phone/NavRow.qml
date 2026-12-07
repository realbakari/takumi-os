// A section of Phone in the rail: its mark, its name, and a count when there is one (tabular, quiet). The section
// open is the accent's faint wash and a rail at its edge; a press opens it at once.
import QtQuick
import "../Look"
import "../Parts"

Pressable {
    id: nav
    property string glyph: "cmd"
    property string title: ""
    property string count: ""
    property string keys: ""             // its shortcut, said quietly when there is no count
    width: parent ? parent.width : implicitWidth
    height: Sizes.navRow
    accessibleName: title + (count ? ", " + count : "")
    Rectangle {
        visible: nav.selected
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        width: Style.stepHair
        height: parent.height - Style.stepBlock
        radius: width / 2
        color: Theme.accent
    }
    Icon {
        id: mark
        anchors.left: parent.left
        anchors.leftMargin: Style.stepGroup
        anchors.verticalCenter: parent.verticalCenter
        name: nav.glyph
        size: Style.icon
        color: nav.selected ? Theme.accent : Theme.withAlpha(Theme.foreground, Style.textDim)
    }
    Label {
        anchors.left: mark.right
        anchors.leftMargin: Style.stepGroup
        anchors.right: tail.left
        anchors.rightMargin: Style.stepItem
        anchors.verticalCenter: parent.verticalCenter
        text: nav.title
        font.pixelSize: Style.body
        dim: nav.selected ? 1 : Style.textDim
    }
    Label {
        id: tail
        anchors.right: parent.right
        anchors.rightMargin: Style.stepGroup
        anchors.verticalCenter: parent.verticalCenter
        text: nav.count || nav.keys
        micro: nav.count === ""
        dim: nav.count ? Style.textDim : Style.textFaint
        font.pixelSize: Style.caption
    }
}
