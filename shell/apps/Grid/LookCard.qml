// How the chosen cells look: what their number is, its decimals, weight, side, and a colour behind or in the letters.
// Each press is done at once and the card stays, so several can be tried; Tab walks it, Escape or a press outside
// closes it. look: the look of the cell you are at, with its form.
import QtQuick
import "../Look"
import "../Parts"
import "../Shared"

FocusScope {
    id: menu
    property bool open: false
    property bool keyed: false
    property var look: ({})
    property string form: ""
    property string sign: "$"
    property point from: Qt.point(0, 0)       // its top right corner
    signal dressed(var look)
    signal plain()
    signal closed()
    anchors.fill: parent
    z: 20
    visible: open || card.visible
    readonly property var tints: ["red", "yellow", "green", "cyan", "blue", "violet"]
    readonly property var tintNames: ({ red: Words.tr("Red"), yellow: Words.tr("Yellow"), green: Words.tr("Green"), cyan: Words.tr("Cyan"), blue: Words.tr("Blue"), violet: Words.tr("Violet") })
    function tint(name) { return name === "violet" ? Theme.magenta : Theme[name] ?? Theme.foreground; }
    function show(x, y, fromKeys) { from = Qt.point(x, y); keyed = !!fromKeys; open = true; forceActiveFocus(); if (fromKeys) first.itemAt(0).forceActiveFocus(); }
    function shut() { if (!open) return; open = false; closed(); }
    Keys.onPressed: event => {
        if (event.key === Qt.Key_Escape) shut();
        else if (event.key === Qt.Key_Right || event.key === Qt.Key_Down) step(true);
        else if (event.key === Qt.Key_Left || event.key === Qt.Key_Up) step(false);
        event.accepted = true;
    }
    function step(on) { const now = Window.activeFocusItem; const next = (now && now !== menu ? now : card).nextItemInFocusChain(on); if (next) next.forceActiveFocus(Qt.TabFocusReason); }

    MouseArea { anchors.fill: parent; enabled: menu.open; acceptedButtons: Qt.AllButtons; onPressed: menu.shut() }
    Popover {
        id: card
        open: menu.open
        instant: menu.keyed
        width: Math.min(menu.width - Style.stepItem * 2, Sizes.lookWidth)
        height: body.implicitHeight + Style.stepBlock * 2
        x: Math.round(Math.max(Style.stepItem, Math.min(menu.from.x - width, menu.width - width - Style.stepItem)))
        y: Math.round(Math.max(Style.stepItem, Math.min(menu.from.y, menu.height - height - Style.stepItem)))
        transformOrigin: Item.TopRight

        component Swatches: Row {
            id: shades
            property string key: ""
            property string named: ""
            spacing: Math.floor((width - Sizes.swatch * 7) / 6)
            Repeater {
                model: [""].concat(menu.tints)
                Pressable {
                    id: one
                    required property string modelData
                    readonly property bool now: (menu.look[shades.key] ?? "") === modelData
                    keyboard: true
                    width: Sizes.swatch; height: Sizes.swatch
                    radius: Style.slotRadius
                    color: modelData === "" ? "transparent" : shades.key === "fill" ? Theme.withAlpha(menu.tint(modelData), Sizes.wash * 2) : "transparent"
                    border.width: now ? Style.focusWidth : Style.hairline
                    border.color: now ? Theme.accent : Theme.tint(Style.lineHair)
                    accessibleName: shades.named + ", " + (modelData === "" ? Words.tr("No colour") : menu.tintNames[modelData])
                    onClicked: menu.dressed({ [shades.key]: modelData === "" ? null : modelData })
                    Label { visible: shades.key === "ink" || one.modelData === ""; anchors.centerIn: parent; text: one.modelData === "" ? "–" : "A"; elide: Text.ElideNone; font.weight: Font.DemiBold; color: one.modelData === "" ? Theme.withAlpha(Theme.foreground, Style.textDim) : menu.tint(one.modelData) }
                }
            }
        }
        Column {
            id: body
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: Style.stepBlock }
            spacing: Style.stepGroup
            Row {
                id: forms
                // Four words of very different lengths ("Pourcentage", "Date"): each has its own, and what is left over is shared.
                readonly property real spare: { let own = Style.stepTight * 3; for (const c of children) own += c.implicitWidth; return (width - own) / 4; }
                width: parent.width
                spacing: Style.stepTight
                Repeater {
                    id: first
                    model: [{ form: "", words: Words.tr("As typed") }, { form: "money", words: Words.tr("Money") }, { form: "percent", words: Words.tr("Percent") }, { form: "date", words: Words.tr("Date") }]
                    TextAct {
                        required property var modelData
                        width: implicitWidth + forms.spare
                        inset: Style.stepTight
                        text: modelData.words
                        on: (menu.form === "number" ? "" : menu.form) === modelData.form
                        onClicked: menu.dressed(modelData.form === "money" ? { form: "money", sign: menu.sign } : { form: modelData.form === "" ? null : modelData.form })
                    }
                }
            }
            Item {
                width: parent.width
                height: Sizes.act
                Label { anchors { left: parent.left; right: fewer.left; rightMargin: Style.stepItem; verticalCenter: parent.verticalCenter } text: Words.tr("Decimals") }
                TextAct { id: fewer; anchors.right: extra.left; anchors.rightMargin: Style.stepTight; icon: "minus"; text: Words.tr("Fewer decimals"); onClicked: menu.dressed({ more: -1 }) }
                TextAct { id: extra; anchors.right: parent.right; icon: "plus"; text: Words.tr("More decimals"); onClicked: menu.dressed({ more: 1 }) }
            }
            Rectangle { width: parent.width; height: Style.hairline; color: Theme.tint(Style.lineHair) }
            Row {
                width: parent.width
                spacing: Style.stepTight
                Repeater {
                    model: [{ key: "bold", words: Words.tr("Bold") }, { key: "italic", words: Words.tr("Italic") }]
                    TextAct {
                        required property var modelData
                        width: (body.width - Style.stepTight) / 2
                        text: modelData.words
                        on: menu.look[modelData.key] === true
                        onClicked: menu.dressed({ [modelData.key]: on ? null : true })
                    }
                }
            }
            Row {
                width: parent.width
                spacing: Style.stepTight
                Repeater {
                    model: [{ side: "left", words: Words.tr("Left") }, { side: "middle", words: Words.tr("Middle") }, { side: "right", words: Words.tr("Right") }]
                    TextAct {
                        required property var modelData
                        width: (body.width - Style.stepTight * 2) / 3
                        text: modelData.words
                        on: menu.look.side === modelData.side
                        onClicked: menu.dressed({ side: on ? null : modelData.side })
                    }
                }
            }
            Rectangle { width: parent.width; height: Style.hairline; color: Theme.tint(Style.lineHair) }
            Label { micro: true; text: Words.tr("Behind") }
            Swatches { width: parent.width; key: "fill"; named: Words.tr("Behind") }
            Label { micro: true; text: Words.tr("Letters") }
            Swatches { width: parent.width; key: "ink"; named: Words.tr("Letters") }
            TextAct { text: Words.tr("Plain again"); x: -inset; onClicked: menu.plain() }
        }
    }
}
