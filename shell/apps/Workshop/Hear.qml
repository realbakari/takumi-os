// The offer to hear the agents you start yourself: what it changes, in words, before the press that does it.
import QtQuick
import "../Look"
import "../Parts"
import "../Shared"

Column {
    id: hear
    property var store: null
    readonly property var unheard: store ? store.kin.filter(k => k.state === "off") : []
    visible: unheard.length > 0
    topPadding: Style.stepRegion
    spacing: Style.stepTight
    Centred { width: parent.width; font.pixelSize: Style.caption; font.weight: Font.Normal; dim: Style.textDim
        text: Words.tr("Running agents appear automatically. Connect to see commands and file changes. This adds hooks to the agent’s settings.") }
    Row {
        anchors.horizontalCenter: parent.horizontalCenter
        Repeater { model: hear.unheard; delegate: TextAct { required property var modelData; enabled: hear.store.busy === ""; text: Words.tr("Connect {name}", { name: modelData.name }); onClicked: hear.store.connect(modelData.agent) } }
    }
}
