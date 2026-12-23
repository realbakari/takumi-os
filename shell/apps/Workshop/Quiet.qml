// When nobody works: a world at rest, and the one thing to do next. Start an agent from here, or let the ones you start
// yourself say what they do, which adds a few lines to that tool's own settings and is taken back the same way.
import QtQuick
import "../Look"
import "../Parts"
import "../Shared"

Item {
    id: quiet
    property var store: null
    readonly property var here: store ? store.kin.filter(k => k.state !== "missing") : []
    readonly property var unheard: here.filter(k => k.state === "off")
    // A world with no land yet: no project is on it.
    Loader {
        id: rest
        anchors.fill: parent
        source: "Globe.qml"
        onLoaded: {
            item.radius = Qt.binding(() => Math.min(quiet.height * 0.46, quiet.width * 0.42)); item.centreX = Qt.binding(() => quiet.width / 2); item.centreY = Qt.binding(() => quiet.height / 2);
            item.air = Qt.binding(() => Theme.foreground); item.quiet = Sizes.airRest;
        }
    }
    Column {
        anchors.centerIn: parent
        width: Math.min(parent.width - Sizes.pad * 2, Style.space(460))
        spacing: Style.stepItem
        Label { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: quiet.store && !quiet.store.loaded ? Words.tr("Looking for agents") : Words.tr("No agent is at work"); font.pixelSize: Sizes.headline; font.weight: Font.DemiBold }
        Centred { width: parent.width; font.weight: Font.Normal; dim: Style.textDim
            text: quiet.here.length ? Words.tr("Start one, here or in a terminal, and its project becomes a world. What it changes lights up on it.") : Words.tr("Install a coding agent, such as Claude Code, Codex or OpenCode, and what it does shows here.") }
        Item { width: 1; height: Style.stepItem }
        Flow {
            id: starts
            anchors.horizontalCenter: parent.horizontalCenter
            width: { let w = -spacing; for (let i = 0; i < buttons.count; i++) w += (buttons.itemAt(i) ? buttons.itemAt(i).width : 0) + spacing; return Math.min(parent.width, Math.max(1, w)); }
            spacing: Style.stepItem
            Repeater { id: buttons; model: quiet.here; delegate: AppAction {
                required property var modelData
                required property int index
                primary: index === 0; height: Style.space(34); width: say.implicitWidth + Style.stepBlock * 2
                accessibleName: say.text
                onClicked: quiet.store.open(modelData.agent)
                Label { id: say; anchors.centerIn: parent; text: Words.tr("Open {name}", { name: parent.modelData.name }); font.weight: parent.labelWeight; color: parent.ink }
            } }
        }
        Hear { store: quiet.store; width: parent.width }
    }
}
