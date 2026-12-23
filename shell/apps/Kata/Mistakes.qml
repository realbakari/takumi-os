// What is wrong with a kata, a mistake at a time: its line, why, how to put it right, and the line written right when
// there is only one way. It goes as the file is saved right.
import QtQuick
import "../Look"
import "../Parts"

Column {
    id: list
    property var errors: []
    spacing: Style.stepBlock
    Repeater {
        model: list.errors
        delegate: Item {
            id: row
            required property var modelData
            width: list.width
            height: words.height
            Label { id: place; width: Sizes.number * 2; text: Words.tr("Line {n}", { n: row.modelData.line }); font.pixelSize: Style.caption; dim: Style.textDim; y: Style.stepHair; elide: Text.ElideNone }
            Column {
                id: words
                x: Math.max(place.width, place.implicitWidth + Style.stepItem)
                width: parent.width - x
                spacing: Style.stepHair
                Label { width: parent.width; text: row.modelData.message; color: Theme.dangerText; wrapMode: Text.WordWrap; elide: Text.ElideNone }
                Label { width: parent.width; text: row.modelData.fix; dim: Style.textDim; wrapMode: Text.WordWrap; elide: Text.ElideNone }
                Label { width: parent.width; visible: text !== ""; text: row.modelData.put ?? ""; font.family: Style.monoFamily; font.pixelSize: Style.caption; wrapMode: Text.WrapAnywhere; elide: Text.ElideNone }
            }
        }
    }
}
