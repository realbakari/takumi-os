// The keypad: one family of keys. The scientific row is the quietest (an outline, no fill), the figures and the
// operators are filled faintly, C, ( ), % and the delete key the same in a dimmer ink, and = alone is in the accent:
// the one thing the page is for. A press gives a little (Style.press); keys typed on the keyboard do not move it.
import QtQuick
import "../Look"

Item {
    id: deck
    signal pressToken(string tok)
    signal pressEval()
    signal pressBackspace()
    signal pressClear()

    readonly property real fixedHeight: Sizes.sciKeyHeight + Style.stepGroup + Style.stepItem * 4
    readonly property real idealHeight: fixedHeight + Sizes.keyHeight * 5
    property real available: idealHeight
    readonly property real keyHeight: Math.max(Sizes.sciKeyHeight, Math.floor((available - fixedHeight) / 5))
    implicitHeight: fixedHeight + keyHeight * 5

    Column {
        anchors.fill: parent
        spacing: Style.stepGroup

        // Quiet scientific strip (borderless text keys, subtle hover wash)
        Row {
            id: sciRow
            width: parent.width
            height: Sizes.sciKeyHeight
            spacing: Style.stepTight

            Repeater {
                model: [
                    { label: "sin",  tok: "sin(" },
                    { label: "cos",  tok: "cos(" },
                    { label: "tan",  tok: "tan(" },
                    { label: "√",    tok: "sqrt(" },
                    { label: "xⁿ",   tok: "^" },
                    { label: "π",    tok: "pi" },
                    { label: "x",    tok: "x" },
                    { label: "ans",  tok: "ans" }
                ]
                delegate: Rectangle {
                    required property var modelData
                    width: (sciRow.width - Style.stepTight * 7) / 8
                    height: Sizes.sciKeyHeight
                    radius: Style.slotRadius
                    color: sciMa.pressed ? Theme.tint(Style.fillPressed) : (sciMa.containsMouse ? Theme.tint(Style.fillHover) : "transparent")
                    border.width: Style.hairline
                    border.color: Theme.tint(Style.lineHair)
                    scale: sciMa.pressed ? Style.press : 1.0
                    Accessible.role: Accessible.Button
                    Accessible.name: modelData.label
                    Accessible.onPressAction: deck.pressToken(modelData.tok)

                    Behavior on color { ColorAnimation { duration: Style.recolor; easing.type: Easing.OutCubic } }
                    Behavior on scale { NumberAnimation { duration: Style.quick; easing.type: Easing.OutCubic } }

                    Text {
                        anchors.centerIn: parent
                        text: modelData.label
                        color: Theme.withAlpha(Theme.foreground, sciMa.containsMouse ? 1 : Style.textDim)
                        font.family: Style.uiFamily
                        font.pixelSize: Style.caption
                        font.weight: 400
                    }
                    MouseArea {
                        id: sciMa
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: deck.pressToken(modelData.tok)
                    }
                }
            }
        }

        // Primary 4-column tactile keypad
        Grid {
            id: mainGrid
            width: parent.width
            columns: 4
            rowSpacing: Style.stepItem
            columnSpacing: Style.stepItem

            Repeater {
                model: [
                    { label: "C",  kind: "fn",      act: "clear" },
                    { label: "( )",kind: "fn",      tok: "(" },
                    { label: "%",  kind: "fn",      tok: "%" },
                    { label: "÷",  kind: "op",      tok: " / " },

                    { label: "7",  kind: "num",     tok: "7" },
                    { label: "8",  kind: "num",     tok: "8" },
                    { label: "9",  kind: "num",     tok: "9" },
                    { label: "×",  kind: "op",      tok: " * " },

                    { label: "4",  kind: "num",     tok: "4" },
                    { label: "5",  kind: "num",     tok: "5" },
                    { label: "6",  kind: "num",     tok: "6" },
                    { label: "−",  kind: "op",      tok: " - " },

                    { label: "1",  kind: "num",     tok: "1" },
                    { label: "2",  kind: "num",     tok: "2" },
                    { label: "3",  kind: "num",     tok: "3" },
                    { label: "+",  kind: "op",      tok: " + " },

                    { label: "0",  kind: "num",     tok: "0" },
                    { label: ".",  kind: "num",     tok: "." },
                    { label: "⌫",  kind: "fn",      act: "back" },
                    { label: "=",  kind: "primary", act: "eval" }
                ]
                delegate: Rectangle {
                    required property var modelData
                    width: (mainGrid.width - Style.stepItem * 3) / 4
                    height: deck.keyHeight
                    radius: Style.rowRadius
                    color: {
                        if (modelData.kind === "primary") {
                            return Theme.withAlpha(Theme.accent, keyMa.pressed ? 0.78 : keyMa.containsMouse ? 0.9 : 1);
                        }
                        if (modelData.kind === "op") {
                            return keyMa.pressed ? Theme.tint(0.16) : (keyMa.containsMouse ? Theme.tint(0.11) : Theme.tint(0.06));
                        }
                        return keyMa.pressed ? Theme.tint(0.12) : (keyMa.containsMouse ? Theme.tint(0.08) : Theme.tint(0.04));
                    }
                    border.width: modelData.kind === "primary" ? 0 : Style.hairline
                    border.color: Theme.tint(0.08)
                    scale: keyMa.pressed ? Style.press : 1.0
                    Accessible.role: Accessible.Button
                    Accessible.name: modelData.act === "back" ? Words.tr("Delete") : modelData.act === "clear" ? Words.tr("Clear") : modelData.label

                    Behavior on color { ColorAnimation { duration: Style.recolor; easing.type: Easing.OutCubic } }
                    Behavior on scale { NumberAnimation { duration: Style.quick; easing.type: Easing.OutCubic } }

                    Text {
                        anchors.centerIn: parent
                        text: modelData.label
                        color: modelData.kind === "primary" ? Theme.background : Theme.withAlpha(Theme.foreground, modelData.kind === "fn" ? Style.textDim : 1)
                        font.family: Style.uiFamily
                        font.pixelSize: modelData.kind === "fn" && modelData.act !== "back" ? Style.body : Style.title
                        font.weight: modelData.kind === "primary" ? Font.DemiBold : Font.Normal
                    }

                    MouseArea {
                        id: keyMa
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: {
                            if (modelData.act === "clear") deck.pressClear();
                            else if (modelData.act === "back") deck.pressBackspace();
                            else if (modelData.act === "eval") deck.pressEval();
                            else deck.pressToken(modelData.tok);
                        }
                    }
                }
            }
        }
    }
}
