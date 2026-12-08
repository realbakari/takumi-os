// The three parts of a move, over every page: Where, What, Bring. The one you are on in the foreground, the ones
// done dimmer, the one to come fainter. Grey only: the accent is kept for the page's action.
import QtQuick
import "../Look"
import "../Parts"

Row {
    id: steps
    property int at: 0
    readonly property var names: ["Where", "What", "Bring"]
    spacing: Style.stepItem
    Accessible.role: Accessible.StaticText
    Accessible.name: Words.tr("Step {n} of 3: {name}", { n: at + 1, name: Words.tr(names[at]) })
    Repeater {
        model: steps.names
        delegate: Row {
            id: step
            required property string modelData
            required property int index
            spacing: Style.stepItem
            Label {
                text: (step.index + 1) + "  " + Words.tr(step.modelData)
                micro: true
                dim: step.index === steps.at ? 1 : step.index < steps.at ? Style.textDim : Style.textFaint
            }
            Rectangle {
                visible: step.index < steps.names.length - 1
                anchors.verticalCenter: parent.verticalCenter
                width: Style.stepBlock
                height: Style.hairline
                color: Theme.tint(Style.lineHair * 2)
            }
        }
    }
}
