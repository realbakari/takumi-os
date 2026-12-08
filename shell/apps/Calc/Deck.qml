// Tactile keypad deck: disciplined proportions (never stretched wide), quiet matte keys,
// hairline top catch, restrained accent "=" key and 0.97 press feedback.
import QtQuick
import "../Look"

Item {
    id: deck
    signal pressToken(string tok)
    signal pressEval()
    signal pressBackspace()
    signal pressClear()

    implicitHeight: sciRow.height + Style.stepGroup + mainGrid.height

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
                    color: sciMa.pressed ? Theme.tint(0.12) : (sciMa.containsMouse ? Theme.tint(0.07) : "transparent")
                    scale: sciMa.pressed && !Style.reduceMotion ? 0.96 : 1.0

                    Behavior on color { ColorAnimation { duration: 120; easing.type: Easing.OutCubic } }
                    Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }

                    Text {
                        anchors.centerIn: parent
                        text: modelData.label
                        color: sciMa.containsMouse ? Theme.foreground : Theme.muted
                        font.family: Style.monoFamily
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
                    height: Sizes.keyHeight
                    radius: Style.rowRadius
                    color: {
                        if (modelData.kind === "primary") {
                            return keyMa.pressed ? Theme.accentTint(0.28) : (keyMa.containsMouse ? Theme.accentTint(0.22) : Theme.accentTint(0.16));
                        }
                        if (modelData.kind === "op") {
                            return keyMa.pressed ? Theme.tint(0.16) : (keyMa.containsMouse ? Theme.tint(0.11) : Theme.tint(0.06));
                        }
                        if (modelData.kind === "fn") {
                            return keyMa.pressed ? Theme.tint(0.12) : (keyMa.containsMouse ? Theme.tint(0.07) : "transparent");
                        }
                        return keyMa.pressed ? Theme.tint(0.12) : (keyMa.containsMouse ? Theme.tint(0.08) : Theme.tint(0.04));
                    }
                    border.width: Style.hairline
                    border.color: modelData.kind === "primary" ? Theme.accentTint(0.45) : (modelData.kind === "fn" ? Theme.tint(0.05) : Theme.tint(0.08))
                    scale: keyMa.pressed && !Style.reduceMotion ? 0.97 : 1.0

                    Behavior on color { ColorAnimation { duration: 120; easing.type: Easing.OutCubic } }
                    Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }

                    Text {
                        anchors.centerIn: parent
                        text: modelData.label
                        color: modelData.kind === "primary" ? Theme.accent : (modelData.kind === "fn" ? Theme.muted : Theme.foreground)
                        font.family: modelData.kind === "num" ? Style.uiFamily : Style.monoFamily
                        font.pixelSize: modelData.kind === "num" || modelData.kind === "op" || modelData.kind === "primary" ? Style.title : Style.body
                        font.weight: modelData.kind === "primary" ? 600 : 400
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
