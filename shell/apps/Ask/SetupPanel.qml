// No assistant yet: instead of a request that fails, one clear way on, "Set up the assistant" (takumi intent
// setup: Claude through Claude Code and your Claude account), and the two keys as quieter choices. The setup
// talks here as it would in the Core: its notes under the buttons, its questions in the field below. Nothing is
// sent anywhere until you choose. See docs/intent.md, "Setting it up".
import QtQuick
import "../Look"
import "../Parts"

Column {
    id: panel
    property Talk talk: null             // the window's conversation, which the setup borrows
    property string why: ""              // why the last request could not be asked, from Intent
    signal setUp(string engine)
    spacing: Style.stepBlock

    Label {
        width: panel.width
        text: "Set up the assistant first"
        font.pixelSize: Style.heading
        font.weight: Font.DemiBold
        horizontalAlignment: Text.AlignHCenter
    }
    Label {
        width: panel.width
        text: panel.why || "Ask runs on Claude, with your Claude account through Claude Code, or on an Anthropic or OpenAI key. Nothing you say or type is sent anywhere until you choose."
        dim: Style.textDim
        wrapMode: Text.WordWrap
        elide: Text.ElideNone
        horizontalAlignment: Text.AlignHCenter
    }
    AskButton {
        anchors.horizontalCenter: parent.horizontalCenter
        text: "Set up the assistant"
        primary: true
        enabled: !(panel.talk && panel.talk.live)
        onClicked: panel.setUp("")
    }
    Row {
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: Style.stepSnug
        AskButton { text: "Use an Anthropic key"; enabled: !(panel.talk && panel.talk.live); onClicked: panel.setUp("anthropic") }
        AskButton { text: "Use an OpenAI key"; enabled: !(panel.talk && panel.talk.live); onClicked: panel.setUp("openai") }
    }
    Label {
        width: panel.width
        visible: text !== ""
        text: panel.talk && panel.talk.meta.kind === "setup" ? (panel.talk.live ? panel.talk.note : panel.talk.said) : ""
        color: panel.talk && panel.talk.ended && panel.talk.code !== 0 && !panel.talk.declined ? Theme.danger : Theme.withAlpha(Theme.foreground, Style.textDim)
        wrapMode: Text.WordWrap
        elide: Text.ElideNone
        horizontalAlignment: Text.AlignHCenter
    }
}
