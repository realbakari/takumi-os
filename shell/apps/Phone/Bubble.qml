// A text in the open conversation: theirs on the left on a faint well, yours on the right on the accent's faint
// wash, never a solid colour; in a group, who said it above theirs. When the next one is a while later, or from the
// other side, the time sits under it. One that failed to send says so in red; one on its way says so quietly.
import QtQuick
import "../Look"
import "../Parts"

Item {
    id: bubble
    property var message: ({})
    property bool showFrom: false
    property bool showTime: false
    property string when: ""
    property bool pending: false
    readonly property bool mine: !!message.mine
    readonly property real widest: Math.min(Sizes.bubbleMax, width * 0.86)   // so whose it is shows by its side
    height: column.implicitHeight + Style.stepTight

    Column {
        id: column
        anchors.left: bubble.mine ? undefined : parent.left
        anchors.right: bubble.mine ? parent.right : undefined
        width: Math.min(bubble.widest, Math.max(body.contentWidthWanted + Style.stepBlock * 2, Style.space(48)))
        spacing: Style.stepHair
        Label {
            visible: bubble.showFrom && !bubble.mine && (bubble.message.from || "") !== ""
            text: bubble.message.from || ""
            micro: true
            leftPadding: Style.stepGroup
        }
        Rectangle {
            width: parent.width
            height: body.implicitHeight + Style.stepGroup * 2 - Style.stepTight
            radius: Sizes.bubbleRadius
            color: bubble.mine ? Theme.accentTint(Style.fillSelected * 1.6) : Theme.tint(Style.fillField)
            border.width: bubble.message.failed ? 1 : 0
            border.color: Theme.danger
            Label {
                id: body
                readonly property real contentWidthWanted: Math.min(Math.ceil(measure.advanceWidth) + Style.stepHair, bubble.widest - Style.stepBlock * 2)
                anchors.left: parent.left
                anchors.leftMargin: Style.stepBlock
                anchors.right: parent.right
                anchors.rightMargin: Style.stepBlock
                anchors.verticalCenter: parent.verticalCenter
                text: (bubble.message.body || "") !== "" ? bubble.message.body : (bubble.message.attachments > 0 ? Words.tr("A picture or a file, on the phone") : "")
                wrapMode: Text.Wrap
                elide: Text.ElideNone
                font.pixelSize: Style.body
                font.weight: Font.Normal
                dim: (bubble.message.body || "") !== "" ? 1 : Style.textDim
                lineHeight: 1.12
                TextMetrics { id: measure; font: body.font; text: body.text }
            }
        }
        Label {
            visible: bubble.showTime || bubble.pending || !!bubble.message.failed
            anchors.right: bubble.mine ? parent.right : undefined
            anchors.left: bubble.mine ? undefined : parent.left
            leftPadding: Style.stepGroup
            rightPadding: Style.stepGroup
            text: bubble.message.failed ? Words.tr("Not sent") : bubble.pending ? Words.tr("Sending…") : bubble.when
            color: bubble.message.failed ? Theme.dangerText : Theme.withAlpha(Theme.foreground, Style.textDim)
            font.pixelSize: Style.caption
        }
    }
}
