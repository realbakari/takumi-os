// Use it: what to do with the sketch, under its button and grown from it. Copy, save as a picture or a PDF, send
// to your phone or someone nearby, put it into a PDF, make it your signature. Replacing a saved signature asks
// first, in place: the question waits on you (amber), and only the verb that replaces it is red.
import QtQuick
import "../Look"
import "../Parts"

Item {
    id: menu
    property var model
    property bool open: false
    signal chosen()
    width: Sizes.menuWidth
    height: body.implicitHeight + Style.stepSnug * 2
    visible: opacity > 0
    opacity: open ? 1 : 0
    scale: open ? 1 : Style.popFrom
    transformOrigin: Item.TopRight
    Behavior on opacity { NumberAnimation { duration: menu.open ? Style.calmFade : Style.fade } }
    Behavior on scale { NumberAnimation { duration: menu.open ? Style.enter : Style.exit; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.easeOut } }

    function use(verb) { model.act(verb); if (verb !== "signature") chosen(); }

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
        spacing: 0

        Label {
            visible: menu.model.empty
            width: parent.width
            leftPadding: Style.stepGroup; rightPadding: Style.stepGroup
            height: Sizes.menuRow
            text: "Draw something first: these use what you draw"
            dim: Style.textDim; font.pixelSize: Style.caption
        }

        // The usual verbs; or, when a saved signature would be replaced, the question.
        Column {
            visible: menu.model.asking === ""
            width: parent.width
            UseRow { glyph: "copy"; text: "Copy as image"; keys: "Super C"; enabled: !menu.model.empty; onClicked: menu.use("copy") }
            UseRow { glyph: "picture"; text: "Save as PNG…"; keys: "Super S"; enabled: !menu.model.empty; onClicked: menu.use("png") }
            UseRow { glyph: "doc"; text: "Save as PDF…"; keys: "Super Shift S"; enabled: !menu.model.empty; onClicked: menu.use("pdf") }
            Rectangle { width: parent.width; height: Style.stepItem + Style.hairline; color: "transparent"
                Rectangle { anchors.centerIn: parent; width: parent.width - Style.stepGroup * 2; height: Style.hairline; color: Theme.tint(Style.lineHair) } }
            UseRow { glyph: "phone"; text: "Send to phone"; enabled: !menu.model.empty; onClicked: menu.use("phone") }
            UseRow { glyph: "send"; text: "Share nearby"; enabled: !menu.model.empty; onClicked: menu.use("nearby") }
            Rectangle { width: parent.width; height: Style.stepItem + Style.hairline; color: "transparent"
                Rectangle { anchors.centerIn: parent; width: parent.width - Style.stepGroup * 2; height: Style.hairline; color: Theme.tint(Style.lineHair) } }
            UseRow { glyph: "intoPdf"; text: "Put into a PDF…"; enabled: !menu.model.empty; onClicked: menu.use("stamp") }
            UseRow { glyph: "signature"; text: "Make this my signature"; enabled: !menu.model.empty; onClicked: menu.use("signature") }
        }

        Column {
            visible: menu.model.asking === "signature"
            width: parent.width
            spacing: Style.stepItem
            topPadding: Style.stepSnug
            Row {
                x: Style.stepGroup
                width: parent.width - Style.stepGroup * 2
                spacing: Style.stepItem
                Rectangle { y: Style.space(6); width: Style.space(8); height: width; radius: width / 2; color: Theme.waiting }
                Label {
                    width: parent.width - Style.space(16)
                    wrapMode: Text.WordWrap; elide: Text.ElideNone
                    text: "You have a saved signature. Put this sketch in its place? The old one cannot be brought back."
                    font.pixelSize: Style.caption
                }
            }
            UseRow { glyph: ""; text: "Replace my signature"; danger: true; onClicked: { menu.model.signature(true); menu.chosen(); } }
            UseRow { glyph: ""; text: "Keep the old one"; onClicked: menu.model.asking = "" }
        }
    }
}
