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
        // The digits roll to the new figure, each in its own place (Parts/Roll.qml).
        Roll {
            id: number
            text: fig.value
            pixelSize: Style.heading
            weight: Font.DemiBold
        }
        Label {
            visible: fig.unit !== ""
            anchors.bottom: number.bottom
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
