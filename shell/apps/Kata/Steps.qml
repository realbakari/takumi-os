// The steps of a plan, or of a button: a number, what it does, and under it when it runs and what stays. One whose
// question answers no is there, faint and without a number, so nothing a file can do is hidden.
import QtQuick
import "../Look"
import "../Parts"

Column {
    id: list
    property var steps: []
    property int at: -1                      // the step being done, counted among those that run; -1, none
    property int done: 0
    spacing: Style.stepGroup
    // What a row shows: the step, and its place among those that run.
    readonly property var rows: { let n = 0; return (steps ?? []).map(s => ({ step: s, n: s.runs ? ++n : 0 })); }

    Repeater {
        model: list.rows
        delegate: Item {
            id: row
            required property var modelData
            readonly property var step: modelData.step
            readonly property bool now: modelData.n > 0 && list.at === modelData.n
            readonly property bool past: modelData.n > 0 && modelData.n <= list.done
            width: list.width
            height: words.height
            Label {
                visible: !row.past
                width: Sizes.number
                y: say.y
                text: row.modelData.n > 0 ? String(row.modelData.n) : "–"
                font.family: Style.monoFamily
                color: row.now ? Theme.accent : Theme.withAlpha(Theme.foreground, Style.textDim)
            }
            Icon { visible: row.past; name: "check"; size: Style.space(16); y: say.y + (say.height - height) / 2; color: Theme.accent }
            Column {
                id: words
                x: Sizes.number
                width: parent.width - x
                spacing: Style.stepHair
                Label {
                    id: say
                    width: parent.width
                    text: row.step.say
                    dim: row.step.runs ? 1 : Style.textDim
                    wrapMode: Text.WordWrap
                    elide: Text.ElideNone
                }
                Label {
                    width: parent.width
                    visible: text !== ""
                    text: [row.step.when, row.step.how === "never" ? Words.tr("Cannot be taken back") : "", row.step.stays].filter(s => s).join(" · ")
                    color: row.step.how === "never" ? Theme.waitingText : Theme.withAlpha(Theme.foreground, Style.textDim)
                    font.pixelSize: Style.caption
                    wrapMode: Text.WordWrap
                    elide: Text.ElideNone
                }
            }
        }
    }
}
