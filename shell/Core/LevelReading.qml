// Reserve a stable width for the reading so dragging through 100 never moves the track.
import QtQuick
import "../Look"
import "../Parts"

Row {
    id: reading
    property color ink
    property int shown
    anchors.verticalCenter: parent.verticalCenter
    // The number in tabular figures, as wide as the widest it can be, so nothing moves as it changes; the
    // unit after it, dimmer than the value.
    Label {
        id: number
        text: reading.shown; font.pixelSize: Style.caption; color: reading.ink
        horizontalAlignment: Text.AlignRight
        elide: Text.ElideNone   // a measured width a fraction short must never turn 100 into "1…"
        font.features: { "tnum": 1 }
        TextMetrics { id: widest; font: number.font; text: "100" }
        width: Math.ceil(widest.advanceWidth) + Style.hairline
    }
    Label { text: "%"; font.pixelSize: Style.caption; color: Qt.rgba(reading.ink.r, reading.ink.g, reading.ink.b, reading.ink.a * Style.textFaint) }
}
