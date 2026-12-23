// One group for the plan or button. Number only steps that run, keeping each condition and warning
// beside the step it applies to. Changing the active step never moves the words.
import QtQuick
import "../Look"
import "../Parts"

Rectangle {
    id: list
    property var steps: []
    property int at: -1                      // the step being done, counted among those that run; -1, none
    property int done: 0
    readonly property var rows: { let n = 0; return (steps ?? []).map(s => ({ step: s, n: s.runs ? ++n : 0 })); }
    implicitHeight: rows.length ? content.height + Style.stepTight * 2 : 0
    radius: Style.tileRadius
    color: Theme.surface
    border.width: Style.hairline
    border.color: Theme.tint(Style.lineHair)
    Accessible.role: Accessible.List

    Column {
        id: content
        x: Style.stepTight; y: x
        width: parent.width - x * 2
        Repeater {
            model: list.rows
            delegate: Rectangle {
                id: row
                required property int index
                required property var modelData
                readonly property var step: modelData.step
                readonly property bool now: modelData.n > 0 && list.at === modelData.n
                readonly property bool past: modelData.n > 0 && modelData.n <= list.done
                width: content.width
                height: Math.max(Style.rowHeightCompact, words.height + Style.stepItem * 2)
                radius: Style.buttonRadius
                color: now ? Theme.accentTint(Style.fillSelected) : "transparent"
                Rectangle {
                    visible: row.index > 0
                    x: words.x
                    width: words.width
                    height: Style.hairline
                    color: Theme.tint(Style.lineHair)
                }
                Label {
                    id: number
                    x: Style.stepItem
                    y: words.y + say.baselineOffset - baselineOffset
                    visible: !row.past
                    text: row.modelData.n > 0 ? String(row.modelData.n) : "–"
                    font.pixelSize: Style.caption
                    color: row.now ? Theme.accentText : Theme.withAlpha(Theme.foreground, Style.textDim)
                }
                Icon {
                    visible: row.past
                    name: "check"
                    size: Style.iconSmall
                    x: number.x
                    y: number.y + (number.height - height) / 2
                    color: Theme.accentText
                }
                Column {
                    id: words
                    x: number.x + Sizes.number
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - x - Style.stepItem
                    spacing: Style.stepHair
                    Label {
                        id: say
                        width: parent.width
                        text: row.step.say
                        dim: row.step.runs ? 1 : Style.textDim
                        wrapMode: Text.Wrap
                        elide: Text.ElideNone
                    }
                    Label {
                        width: parent.width
                        visible: text !== ""
                        text: [row.step.when, row.step.how === "never" ? Words.tr("Cannot be taken back") : "", row.step.stays].filter(s => s).join(" · ")
                        color: row.step.how === "never" ? Theme.waitingText : Theme.withAlpha(Theme.foreground, Style.textDim)
                        font.pixelSize: Style.caption
                        font.weight: Font.Normal
                        wrapMode: Text.Wrap
                        elide: Text.ElideNone
                    }
                }
            }
        }
    }
}
