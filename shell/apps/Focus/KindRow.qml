// A kind of focus you made: its name, and in one line what it does (its length, the apps it opens, its look, who
// still gets through). Chosen, it has the Palette's wash and the accent's rail, and Start uses it. Edit shows
// under the pointer and on the chosen one.
import QtQuick
import "../Look"
import "../Parts"

Pressable {
    id: row
    property var kind: ({})
    property var store: null                 // FocusModel, for its words
    signal edit()
    implicitHeight: Math.max(Sizes.kindRow, words.implicitHeight + Style.space(16))
    accessibleName: (kind.name ?? "") + ", " + (store ? store.kindWords(kind) : "")
    keyboard: true

    Rectangle {
        x: 0
        anchors.verticalCenter: parent.verticalCenter
        width: Sizes.rail
        height: parent.height * 0.5
        radius: width / 2
        color: Theme.accent
        opacity: row.selected ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Style.recolor } }
    }
    Column {
        id: words
        anchors.left: parent.left
        anchors.leftMargin: Style.space(14)
        anchors.right: editVerb.left
        anchors.rightMargin: Style.space(8)
        anchors.verticalCenter: parent.verticalCenter
        spacing: Style.space(2)
        Label {
            width: parent.width
            text: row.kind.name ?? ""
            font.pixelSize: Style.subtitle
        }
        Label {
            width: parent.width
            text: row.store ? row.store.kindWords(row.kind) : ""
            font.pixelSize: Style.caption
            dim: Style.textDim
            wrapMode: Text.Wrap
            maximumLineCount: 2
        }
    }
    Verb {
        id: editVerb
        anchors.right: parent.right
        anchors.rightMargin: Style.space(8)
        anchors.verticalCenter: parent.verticalCenter
        small: true
        text: Words.tr("Edit")
        opacity: row.hovered || row.selected || hovered ? 1 : 0
        onClicked: row.edit()
    }
}
