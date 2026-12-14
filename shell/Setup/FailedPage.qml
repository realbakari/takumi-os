// The install stopped: where, in its own words, and the last lines of its log. At a first start, the owner's
// account: nothing is lost, and trying again starts over.
import QtQuick
import "../Look"
import "../Parts"

Page {
    id: page
    key: "failed"
    title: page.setup.firstStart ? Words.tr("Your account could not be set up") : Words.tr("Takumi could not be installed")
    readonly property string where: page.setup.failure !== "" ? Words.tr("It stopped at “{step}”.", { step: Words.tr(page.setup.failure) }) : Words.tr("It stopped before it finished.")
    detail: page.where + " " + (page.setup.firstStart ? Words.tr("Nothing on this computer was lost. Trying again starts over.")
          : Words.tr("The disk may be partly erased; nothing else on this computer changed. Trying again starts over."))
    back: ""                          // Esc must not turn the computer off: Turn off is the quiet way beside Try again
    other: Words.tr("Turn off")
    next: Words.tr("Try again")
    Rectangle {
        width: parent.width
        height: log.implicitHeight + Style.space(24)
        visible: page.setup.failureLog.length > 0
        radius: Style.fieldRadius
        color: Theme.tint(Style.fillField)
        Text {
            id: log
            x: Style.space(14); y: Style.space(12)
            width: parent.width - Style.space(28)
            text: page.setup.failureLog.join("\n")
            color: Theme.withAlpha(Theme.foreground, Style.textDim)
            font.family: Style.monoFamily
            font.pixelSize: Style.caption
            wrapMode: Text.Wrap
            textFormat: Text.PlainText
        }
    }
}
