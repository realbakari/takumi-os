// The one Text the shell uses. PlainText unless a caller escapes its own markup; no window title injects markup.
// `micro: true` gives the small label used for kinds, sections and keys: 12 px, weight 600, in sentence case.
import QtQuick
import "../Look"

Text {
    id: label
    property real dim: micro ? Style.textMicro : 1.0
    property bool micro: false
    color: Theme.withAlpha(Theme.foreground, dim)
    font.family: Style.uiFamily
    font.pixelSize: micro ? Style.micro : Style.body
    font.weight: micro ? Font.DemiBold : Font.Medium
    font.capitalization: Font.MixedCase
    // Tracking follows the size the label is drawn at (Style.tracking), and from the one large size up Inter's display
    // cut draws it (Style.familyFor), so a caller only sets the size. Set when the font changes, not bound: a binding
    // that reads `font` and writes it is a loop. A caller with spacing of its own sets `tracked: false`; another
    // family (the mono one) is left as it is.
    property bool tracked: true
    function fit() {
        if (!tracked) return;
        const px = font.pixelSize;
        const ls = micro ? Style.micro * Style.microTracking : px * Style.tracking(px);
        if (Math.abs(font.letterSpacing - ls) > 0.001) font.letterSpacing = ls;
        if (font.family === Style.uiFamily || font.family === "Inter Display") {
            const f = Style.familyFor(px);
            if (font.family !== f) font.family = f;
        }
    }
    onFontChanged: fit()
    onMicroChanged: fit()
    Component.onCompleted: fit()
    Connections {
        target: Style
        function onUiFamilyChanged() { label.font.family = Style.familyFor(label.font.pixelSize); }
    }
    // Tabular figures line up columns of numbers. Inter's tabular set also widens the hyphen ("Open - Meteo"), so
    // text with a hyphen keeps its proportional one; a column of sizes or times has none.
    font.features: { "tnum": /[0-9]/.test(text) && text.indexOf("-") < 0 ? 1 : 0 }
    textFormat: Text.PlainText
    renderType: Text.NativeRendering
    elide: Text.ElideRight
    verticalAlignment: Text.AlignVCenter
    // An Arabic or Hebrew name in a list lines up with the names above it, as its reader expects of a list in this
    // language; left to itself Qt sets it against the far side. A caller that centres or right-aligns still does.
    horizontalAlignment: Text.AlignLeft
    // Text and its background must switch palettes in the same frame.
}
