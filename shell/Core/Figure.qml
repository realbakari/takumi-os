// One figure in a panel: what it is on the left in grey, the number on the right in tabular figures with its
// unit dimmer, as BatteryHistory lists them. `figures` is a list of [number, unit]: [[3, "h"], [10, "min"]].
import QtQuick
import "../Look"
import "../Parts"

Item {
    id: fig
    property string what: ""
    property var figures: []
    // Words longer in another language wrap onto a second line rather than run under the number.
    implicitHeight: Math.max(Style.body + Style.stepTight, whatLabel.implicitHeight)
    Label {
        id: whatLabel
        anchors { left: parent.left; right: row.left; rightMargin: Style.stepItem; verticalCenter: parent.verticalCenter }
        text: fig.what; font.pixelSize: Style.caption; dim: Style.textDim; wrapMode: Text.WordWrap
    }
    Row {
        id: row
        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
        spacing: Style.stepTight
        Repeater {
            model: fig.figures
            delegate: Row {
                required property var modelData
                spacing: Style.stepHair
                Label { text: String(modelData[0]); elide: Text.ElideNone }
                Label { visible: text !== ""; text: modelData[1]; elide: Text.ElideNone; dim: Style.textMicro }
            }
        }
    }
}
