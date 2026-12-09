// The paper under the ink, chosen under its button and grown from it: plain, dots, squares or lines. The one in use
// is the accent's. Kept with the sketch; its guides stay out of the sketch's picture, as the menu says.
import QtQuick
import "../Look"
import "../Parts"

Item {
    id: menu
    property var model
    property bool open: false
    signal chosen()
    width: Math.max(Sizes.paperWidth, plainRow.implicitWidth, dotsRow.implicitWidth, squaresRow.implicitWidth, linesRow.implicitWidth) + Style.stepSnug * 2
    height: body.implicitHeight + Style.stepSnug * 2
    visible: opacity > 0
    opacity: open ? 1 : 0
    scale: open ? 1 : Style.popFrom
    transformOrigin: Item.TopLeft
    Behavior on opacity { NumberAnimation { duration: menu.open ? Style.calmFade : Style.fade } }
    Behavior on scale { NumberAnimation { duration: menu.open ? Style.enter : Style.exit; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.easeOut } }

    function use(p) { model.setPaper(p); chosen(); }

    Elevation { anchors.fill: parent; level: 16; radius: Sizes.menuRadius }
    Rectangle {
        anchors.fill: parent
        radius: Sizes.menuRadius
        color: Theme.surface
        border.width: Style.hairline
        border.color: Theme.tint(Style.lineHair)
    }
    // A press inside the menu stays in it, and never reaches the paper under it.
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }

    Column {
        id: body
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: Style.stepSnug }
        UseRow { id: plainRow; glyph: "paperPlain"; text: Words.tr("Plain"); current: menu.model.paper === "plain"; onClicked: menu.use("plain") }
        UseRow { id: dotsRow; glyph: "paperDots"; text: Words.tr("Dots"); current: menu.model.paper === "dots"; onClicked: menu.use("dots") }
        UseRow { id: squaresRow; glyph: "paperSquares"; text: Words.tr("Squares"); current: menu.model.paper === "squares"; onClicked: menu.use("squares") }
        UseRow { id: linesRow; glyph: "paperLines"; text: Words.tr("Lines"); current: menu.model.paper === "lines"; onClicked: menu.use("lines") }
        Label {
            width: parent.width
            leftPadding: Style.stepGroup; rightPadding: Style.stepGroup
            topPadding: Style.stepTight; bottomPadding: Style.stepSnug
            wrapMode: Text.WordWrap; elide: Text.ElideNone
            text: Words.tr("The guides stay on screen: saved and copied pictures leave them out")
            micro: true
            dim: Style.textFaint
        }
    }
}
