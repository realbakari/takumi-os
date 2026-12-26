// A page or a section to go to: its title, and what it helps you do.
import QtQuick
import "../Look"
import "../Parts"

Pressable {
    id: way
    property string title: ""
    property string says: ""
    property string of: ""                   // the page a section is on
    property bool chosen: false              // by the arrows, from the find box
    keyboard: true
    accessibleName: [title, of, says].filter(Boolean).join(", ")
    height: said.height + Style.stepItem * 2
    selected: chosen
    Column {
        id: said
        anchors { left: parent.left; right: mark.left; leftMargin: Style.stepGroup; rightMargin: Style.stepItem; verticalCenter: parent.verticalCenter }
        spacing: Style.stepHair
        Row {
            width: parent.width
            spacing: Style.stepItem
            Label { id: name; width: Math.min(implicitWidth, parent.width); text: way.title; font.pixelSize: Style.subtitle }
            Label {
                width: Math.max(0, parent.width - name.width - parent.spacing)
                anchors.baseline: name.baseline
                visible: way.of !== "" && width > Style.space(40)
                text: way.of
                font.pixelSize: Style.caption; font.weight: Font.Normal
                dim: Style.textDim
            }
        }
        Label {
            width: parent.width
            visible: way.says !== ""
            text: way.says
            font.pixelSize: Style.caption; font.weight: Font.Normal
            dim: Style.textDim
            wrapMode: Text.WordWrap
            maximumLineCount: 2
        }
    }
    Icon { id: mark; anchors { right: parent.right; rightMargin: Style.stepGroup; verticalCenter: parent.verticalCenter } name: "chevron"; size: Style.iconSmall; opacity: way.hovered || way.chosen ? 1 : Style.textFaint }
}
