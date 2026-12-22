// The words over a panel's rows, on the edge the rows' own words stand on (Style.stepGroup in): `micro: true` for a
// heading ("Output", "Coding agents"), else a sentence that wraps.
import QtQuick
import "../Look"
import "../Parts"

Label {
    x: Style.stepGroup
    width: parent ? parent.width - 2 * Style.stepGroup : implicitWidth
    font.pixelSize: micro ? Style.micro : Style.caption
    dim: micro ? Style.textMicro : Style.textDim
    wrapMode: micro ? Text.NoWrap : Text.WordWrap
}
