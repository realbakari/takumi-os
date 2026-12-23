// What the last press did, under what was pressed: a line, red when it did not work, and a line for each thing that stays.
import QtQuick
import "../Look"
import "../Parts"

Column {
    id: said
    property var store: null
    property int item: 0                     // the line of the button it is under; 0, the plan's
    readonly property bool here: !!store && store.said !== "" && store.saidBy === item
    visible: here
    spacing: Style.stepTight
    Label {
        width: parent.width
        text: said.here ? said.store.said : ""
        color: said.here && said.store.failed ? Theme.dangerText : Theme.withAlpha(Theme.foreground, Style.textDim)
        font.pixelSize: Style.caption
        wrapMode: Text.WordWrap
        elide: Text.ElideNone
        Accessible.role: Accessible.AlertMessage
        Accessible.name: text
    }
    Repeater {
        model: said.here ? said.store.remains : []
        delegate: Label {
            required property string modelData
            width: said.width
            text: modelData
            font.pixelSize: Style.caption
            dim: Style.textDim
            wrapMode: Text.WordWrap
            elide: Text.ElideNone
        }
    }
}
