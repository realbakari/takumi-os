// No assistant yet: instead of a request that fails, one clear way on, "Set up the assistant" (takumi intent
// setup: Claude through Claude Code and your Claude account), and the two keys and a model on this computer as
// quieter choices. The setup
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
    // Intent says why in the Palette's words (lib/intent.sh, intent_ready: exit 3); here the way on is the buttons
    // just below, so each reason is said in this window's words. One not known here is shown as it came.
    readonly property string reason: {
        const w = String(why || "");
        let m;
        if (w === "" || /^The assistant is not set up\b/.test(w)) return "";
        if (/^Claude Code is not installed\b/.test(w)) return Words.tr("Claude Code is not on this computer yet. Set up the assistant installs it and signs you in with your Claude account.");
        if (/^The assistant has no Anthropic key\b/.test(w)) return Words.tr("There is no Anthropic key yet. Choose Use an Anthropic key below.");
        if (/^The assistant has no OpenAI key\b/.test(w)) return Words.tr("There is no OpenAI key yet. Choose Use an OpenAI key below.");
        if (/^The assistant has no model on this computer\b/.test(w)) return Words.tr("There is no model on this computer yet. Choose Use a model on this computer below.");
        if (/^Ollama, which runs models, is not on this computer\b/.test(w)) return Words.tr("Ollama, which runs models, is not on this computer yet. Use a model on this computer below gets it.");
        if (/^The model runtime did not start\b/.test(w)) return Words.tr("The model runtime did not start. Try again, or choose another way below.");
        if ((m = w.match(/^(.+) is not on this computer any more\b/))) return Words.tr("{model} is not on this computer any more. Download it again on the Models page.", { model: m[1] });
        return w;
    }
    spacing: Style.stepBlock

    Label {
        width: panel.width
        text: Words.tr("Set up the assistant first")
        wrapMode: Text.WordWrap
        elide: Text.ElideNone
        font.pixelSize: Style.heading
        font.weight: Font.DemiBold
        horizontalAlignment: Text.AlignHCenter
    }
    Label {
        width: panel.width
        text: panel.reason || Words.tr("Ask runs on Claude, with your Claude account through Claude Code, on an Anthropic or OpenAI key, or on a model on this computer. Nothing you say or type is sent anywhere until you choose.")
        dim: Style.textDim
        wrapMode: Text.WordWrap
        elide: Text.ElideNone
        horizontalAlignment: Text.AlignHCenter
    }
    AskButton {
        anchors.horizontalCenter: parent.horizontalCenter
        text: Words.tr("Set up the assistant")
        primary: true
        enabled: !(panel.talk && panel.talk.live)
        onClicked: panel.setUp("")
    }
    // Side by side when they fit; one above the other when a longer language makes them wider than the panel.
    Grid {
        anchors.horizontalCenter: parent.horizontalCenter
        columns: anthropicKey.width + openaiKey.width + localModel.width + spacing * 2 > panel.width ? 1 : 3
        spacing: Style.stepSnug
        horizontalItemAlignment: Grid.AlignHCenter
        AskButton { id: anthropicKey; text: Words.tr("Use an Anthropic key"); enabled: !(panel.talk && panel.talk.live); onClicked: panel.setUp("anthropic") }
        AskButton { id: openaiKey; text: Words.tr("Use an OpenAI key"); enabled: !(panel.talk && panel.talk.live); onClicked: panel.setUp("openai") }
        AskButton { id: localModel; text: Words.tr("Use a model on this computer"); enabled: !(panel.talk && panel.talk.live); onClicked: panel.setUp("local") }
    }
    Label {
        width: panel.width
        visible: text !== ""
        text: panel.talk && panel.talk.meta.kind === "setup" ? (panel.talk.live ? panel.talk.note : panel.talk.said) : ""
        color: panel.talk && panel.talk.ended && panel.talk.code !== 0 && !panel.talk.declined ? Theme.dangerText : Theme.withAlpha(Theme.foreground, Style.textDim)
        wrapMode: Text.WordWrap
        elide: Text.ElideNone
        horizontalAlignment: Text.AlignHCenter
    }
}
