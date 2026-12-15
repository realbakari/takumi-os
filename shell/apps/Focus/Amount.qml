// A length of time as numbers and units: the numbers tabular and in full ink, each unit smaller and dimmer, on
// one baseline ("1 h 20 min"). parts comes from FocusModel.parts().
import QtQuick
import "../Look"
import "../Parts"

Row {
    id: amount
    property var parts: []
    property int size: Style.body
    property int unitSize: Style.caption
    property real light: 1.0                 // the numbers' alpha: dimmer on a day that is not today
    property int weight: Font.Medium
    spacing: Style.space(3)
    Accessible.role: Accessible.StaticText
    Accessible.name: parts.map(p => p.n + " " + p.u).join(" ")

    Repeater {
        model: amount.parts
        delegate: Row {
            required property var modelData
            required property int index
            spacing: Style.space(2)
            leftPadding: index > 0 ? Style.space(4) : 0
            Label {
                id: figure
                text: modelData.n
                font.pixelSize: amount.size
                font.weight: amount.weight
                // Tracking by size: the large time tightens as display type does, or "25" reads as "2 5".
                tracked: false; font.letterSpacing: amount.size * (amount.size > Style.display ? Style.displayTracking
                                                   : amount.size >= Style.heading ? Style.headingTracking : Style.bodyTracking)
                dim: amount.light
                elide: Text.ElideNone
            }
            Label {
                anchors.baseline: figure.baseline
                text: modelData.u
                font.pixelSize: amount.unitSize
                dim: Style.textDim * amount.light
                elide: Text.ElideNone
            }
        }
    }
}
