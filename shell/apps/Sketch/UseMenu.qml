// Use it: what to do with the sketch, under its button and grown from it. Copy, save as a picture or a PDF, send
// to your phone or someone nearby, put it into a PDF, make it your signature. Replacing a saved signature asks
// first, in place: the question waits on you (amber), and only the verb that replaces it is red. Never taller than the
// room under its button (most): in a short window its verbs scroll inside it.
import QtQuick
import "../Look"
import "../Parts"

Item {
    id: menu
    property var model
    property bool open: false
    property real most: Infinity     // the room there is under the button
    signal chosen()
    // As wide as its longest verb needs, never narrower than the usual width: longer words (German, French) widen
    // the menu rather than being cut short.
    width: Math.max(Sizes.menuWidth, copyRow.implicitWidth, pngRow.implicitWidth, pdfRow.implicitWidth, phoneRow.implicitWidth,
                    nearbyRow.implicitWidth, stampRow.implicitWidth, signRow.implicitWidth, replaceRow.implicitWidth, keepRow.implicitWidth) + Style.stepSnug * 2
    height: Math.min(body.implicitHeight + Style.stepSnug * 2, Math.max(Sizes.menuRow + Style.stepSnug * 2, most))
    visible: opacity > 0
    opacity: open ? 1 : 0
    scale: open ? 1 : Style.popFrom
    transformOrigin: Item.TopRight
    Behavior on opacity { NumberAnimation { duration: menu.open ? Style.calmFade : Style.fade } }
    Behavior on scale { NumberAnimation { duration: menu.open ? Style.enter : Style.exit; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.easeOut } }

    onOpenChanged: if (open) scroller.contentY = 0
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

    Flickable {
        id: scroller
        anchors { fill: parent; margins: Style.stepSnug }
        contentWidth: width
        contentHeight: body.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        interactive: contentHeight > height
        // The marks are Shapes, whose curve renderer draws past a clip: scrolled, the verbs are drawn into a layer of
        // the menu's own size, so none shows over the tools above it.
        layer.enabled: interactive

        Column {
            id: body
            width: scroller.width
            spacing: 0

            Label {
                visible: menu.model.empty
                width: parent.width
                leftPadding: Style.stepGroup; rightPadding: Style.stepGroup
                height: Math.max(Sizes.menuRow, implicitHeight)
                topPadding: Style.stepItem; bottomPadding: Style.stepItem
                wrapMode: Text.WordWrap; elide: Text.ElideNone
                text: Words.tr("Draw something first: these use what you draw")
                dim: Style.textDim; font.pixelSize: Style.caption
            }

            // The usual verbs; or, when a saved signature would be replaced, the question.
            Column {
                visible: menu.model.asking === ""
                width: parent.width
                UseRow { id: copyRow; glyph: "copy"; text: Words.tr("Copy as image"); keys: "Super C"; enabled: !menu.model.empty; onClicked: menu.use("copy") }  // words: key names stay as printed on the keys
                UseRow { id: pngRow; glyph: "picture"; text: Words.tr("Save as PNG…"); keys: "Super S"; enabled: !menu.model.empty; onClicked: menu.use("png") }  // words: key names stay as printed on the keys
                UseRow { id: pdfRow; glyph: "doc"; text: Words.tr("Save as PDF…"); keys: "Super Shift S"; enabled: !menu.model.empty; onClicked: menu.use("pdf") }  // words: key names stay as printed on the keys
                Rectangle { width: parent.width; height: Style.stepItem + Style.hairline; color: "transparent"
                    Rectangle { anchors.centerIn: parent; width: parent.width - Style.stepGroup * 2; height: Style.hairline; color: Theme.tint(Style.lineHair) } }
                UseRow { id: phoneRow; glyph: "phone"; text: Words.tr("Send to phone"); enabled: !menu.model.empty; onClicked: menu.use("phone") }
                UseRow { id: nearbyRow; glyph: "send"; text: Words.tr("Share nearby"); enabled: !menu.model.empty; onClicked: menu.use("nearby") }
                Rectangle { width: parent.width; height: Style.stepItem + Style.hairline; color: "transparent"
                    Rectangle { anchors.centerIn: parent; width: parent.width - Style.stepGroup * 2; height: Style.hairline; color: Theme.tint(Style.lineHair) } }
                UseRow { id: stampRow; glyph: "intoPdf"; text: Words.tr("Put into a PDF…"); enabled: !menu.model.empty; onClicked: menu.use("stamp") }
                UseRow { id: signRow; glyph: "signature"; text: Words.tr("Make this my signature"); enabled: !menu.model.empty; onClicked: menu.use("signature") }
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
                        text: Words.tr("You have a saved signature. Put this sketch in its place? The old one cannot be brought back.")
                        font.pixelSize: Style.caption
                    }
                }
                UseRow { id: replaceRow; glyph: ""; text: Words.tr("Replace my signature"); danger: true; onClicked: { menu.model.signature(true); menu.chosen(); } }
                UseRow { id: keepRow; glyph: ""; text: Words.tr("Keep the old one"); onClicked: menu.model.asking = "" }
            }
        }
    }
}
