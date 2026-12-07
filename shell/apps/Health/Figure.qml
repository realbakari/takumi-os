// A real number with its unit and what it is: "91 %" over "Health". Tabular figures, so a number that changes every
// few seconds keeps its width; the unit dimmer than the value; the label in the small labels' voice.
import QtQuick
import "../Look"
import "../Parts"

Column {
    id: fig
    property string label: ""
    property string value: ""
    property string unit: ""
    spacing: Style.stepHair
    Accessible.role: Accessible.StaticText
    Accessible.name: label + ": " + value + (unit ? " " + unit : "")

    Row {
        spacing: Style.stepTight
        Label {
            id: number
            text: fig.value
            font.pixelSize: Style.heading
            font.weight: Font.DemiBold
            elide: Text.ElideNone
        }
        Label {
            visible: fig.unit !== ""
            anchors.baseline: number.baseline
            text: fig.unit
            font.pixelSize: Style.caption
            dim: Style.textMicro
            elide: Text.ElideNone
        }
    }
    Label {
        text: fig.label
        micro: true
    }
}
