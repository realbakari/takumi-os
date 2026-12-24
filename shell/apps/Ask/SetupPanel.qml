// No assistant yet: instead of a request that fails, one clear way on, "Use Claude for the assistant" (takumi intent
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
    // just below, so each reason is said in this window's words. One not known here is shown as it came. It comes in
    // the person's language, so it is known by the same sentence said here.
    readonly property string reason: {
        const w = String(why || "");
        const is = (said, args) => w === Words.tr(said, args);
        const row = name => ({ row: Words.tr(name) });
        if (w === "" || is("The assistant is not set up. Type assistant in the Palette to choose Claude, OpenAI or a model on this computer.")) return "";
        if (is("Claude Code is not installed. Choose “{row}” in the Palette.", row("Use Claude for the assistant")))
            return Words.tr("Claude Code is not on this computer yet. Choose “{row}” to install it and sign in with your Claude account.", row("Use Claude for the assistant"));
        const noKey = "The assistant has no {provider} key yet. Choose “{row}” in the Palette.";
        if (is(noKey, { provider: "Anthropic", row: Words.tr("Use an Anthropic API key for the assistant") })) return Words.tr("There is no Anthropic key yet. Choose Use an Anthropic key below.");
        if (is(noKey, { provider: "OpenAI", row: Words.tr("Use OpenAI for the assistant") })) return Words.tr("There is no OpenAI key yet. Choose Use an OpenAI key below.");
        const local = row("Use a model on this computer for the assistant");
        if (is("The assistant has no model on this computer yet. Choose “{row}” in the Palette.", local)) return Words.tr("There is no model on this computer yet. Choose Use a model on this computer below.");
        if (is("Ollama, which runs models, is not on this computer. Choose “{row}” in the Palette.", local)) return Words.tr("Ollama, which runs models, is not on this computer yet. Use a model on this computer below gets it.");
        if (is("The model runtime did not start. journalctl --user -u takumi-models says why.")) return Words.tr("The model runtime did not start. Try again, or choose another way below.");
        // The model's name stands wherever the language puts it: what is around it says which sentence this is.
        const round = Words.tr("{model} is not on this computer any more. takumi model get {model} downloads it again.", { model: "\n" }).split("\n");
        if (round.length > 2 && w.startsWith(round[0]) && w.endsWith(round[round.length - 1]) && w.indexOf(round[1], round[0].length) > 0)
            return Words.tr("{model} is not on this computer any more. Download it again on the Models page.", { model: w.slice(round[0].length, w.indexOf(round[1], round[0].length)) });
        return w;
    }
    spacing: Style.stepBlock

    Label {
        wrapMode: Text.Wrap
        elide: Text.ElideNone
        width: panel.width
        text: Words.tr("Choose an assistant")
        font.pixelSize: Style.heading
        font.weight: Font.DemiBold
    }
    Label {
        wrapMode: Text.Wrap
        elide: Text.ElideNone
        width: panel.width
        text: panel.reason || Words.tr("Ask runs on Claude, with your Claude account through Claude Code, on an Anthropic or OpenAI key, or on a model on this computer. Nothing you say or type is sent anywhere until you choose.")
        dim: Style.textDim
    }
    Column {
        width: panel.width
        spacing: Style.stepSnug
        Repeater {
            model: [
                { engine: "claude", title: Words.tr("Use Claude for the assistant") },
                { engine: "anthropic", title: Words.tr("Use an Anthropic key") },
                { engine: "openai", title: Words.tr("Use an OpenAI key") },
                { engine: "local", title: Words.tr("Use a model on this computer") }
            ]
            delegate: AppAction {
                id: choice
                required property var modelData
                width: panel.width
                height: Math.max(AskStyle.button, titleLabel.implicitHeight + 2 * Style.stepSnug)
                primary: modelData.engine === "claude"
                enabled: !(panel.talk && panel.talk.live)
                accessibleName: modelData.title
                onClicked: panel.setUp(modelData.engine)
                Label {
                    id: titleLabel
                    anchors.centerIn: parent
                    width: Math.max(1, parent.width - 2 * Style.stepItem)
                    text: choice.modelData.title
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    elide: Text.ElideNone
                    font.weight: choice.labelWeight
                    color: choice.primary && choice.enabled ? Theme.accentInk : Theme.foreground
                }
            }
        }
    }
    Label {
        wrapMode: Text.Wrap
        elide: Text.ElideNone
        width: panel.width
        visible: text !== ""
        text: panel.talk && panel.talk.meta.kind === "setup" ? (panel.talk.live ? panel.talk.note : panel.talk.said) : ""
        color: panel.talk && panel.talk.ended && panel.talk.code !== 0 && !panel.talk.declined ? Theme.dangerText : Theme.withAlpha(Theme.foreground, Style.textDim)
    }
}
