// The paper under the ink, chosen under its button and grown from it: plain, dots, squares or lines. The one in use
// is the accent's. Kept with the sketch; its guides stay out of the sketch's picture, as the menu says.
import QtQuick
import "../Look"
import "../Parts"

Popover {
    id: menu
    property var model
    signal chosen()
    width: Math.max(Sizes.paperWidth, plainRow.implicitWidth, dotsRow.implicitWidth, squaresRow.implicitWidth, linesRow.implicitWidth) + Style.menuPad * 2
    height: body.implicitHeight + Style.menuPad * 2
    transformOrigin: Item.TopLeft

    function use(p) { model.setPaper(p); chosen(); }

    Column {
        id: body
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: Style.menuPad }
        UseRow { id: plainRow; glyph: "paperPlain"; text: Words.tr("Plain"); current: menu.model.paper === "plain"; onClicked: menu.use("plain") }
        UseRow { id: dotsRow; glyph: "paperDots"; text: Words.tr("Dots"); current: menu.model.paper === "dots"; onClicked: menu.use("dots") }
        UseRow { id: squaresRow; glyph: "paperSquares"; text: Words.tr("Squares"); current: menu.model.paper === "squares"; onClicked: menu.use("squares") }
        UseRow { id: linesRow; glyph: "paperLines"; text: Words.tr("Ruled"); current: menu.model.paper === "lines"; onClicked: menu.use("lines") }
        Label {
            width: parent.width
            leftPadding: Style.stepGroup; rightPadding: Style.stepGroup
            topPadding: Style.stepTight; bottomPadding: Style.menuPad
            wrapMode: Text.WordWrap; elide: Text.ElideNone
            text: Words.tr("The guides stay on screen: saved and copied pictures leave them out")
            micro: true
            dim: Style.textFaint
        }
    }
}
