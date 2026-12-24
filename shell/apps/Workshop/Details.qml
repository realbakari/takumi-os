// Under an agent's pages: what you asked for, its own steps, what it ran and how that went, and what it left outside its
// project. Only what there is: a column with nothing to say is not drawn.
import QtQuick
import Quickshell
import "../Look"
import "../Parts"
import "../Shared"
import "Read.js" as Read

Item {
    id: details
    property var store: null
    property var agent: null
    property real big: 1
    readonly property var k: agent ? agent.know : null
    readonly property var plan: agent && !store.past ? agent.plan : []
    readonly property var runs: k ? k.runs.slice(-6).reverse() : []
    readonly property var leftover: agent && !store.past ? store.outside.filter(o => o.s === agent.s) : []
    readonly property bool deaf: !!agent && !agent.hears && store.kin.some(k => k.agent === agent.agent && k.state === "off")   // it could be heard, once you say so
    readonly property int columns: 1 + (plan.length ? 1 : 0) + (runs.length ? 1 : 0) + (leftover.length ? 1 : 0)
    readonly property bool stacked: width < Sizes.narrowBelow
    readonly property int each: Math.min(Sizes.sheetWide * big, ((stacked ? width : width - Style.stepRegionWide * (columns - 1)) / (stacked ? 1 : columns)))
    AgentCard { id: words; visible: false; store: details.store; agent: details.agent }

    component Head: Label { micro: true; font.pixelSize: Style.micro * details.big; width: details.each; bottomPadding: Style.stepSnug }
    component Line: Item {
        id: line
        property string mark: ""
        property color markInk: Theme.foreground
        property string text: ""
        property string end: ""
        property string act: ""
        property string note: ""
        property bool strong: false
        property bool bad: false
        property bool mono: false
        signal pressed()
        width: details.each; height: Math.max(Math.round(Sizes.detailRow * details.big), button.visible ? Sizes.act : 0)
        Label { id: sign; visible: line.mark !== ""; width: Math.round(Style.space(18) * details.big); anchors.verticalCenter: parent.verticalCenter; text: line.mark; font.pixelSize: Style.caption * details.big; color: line.markInk }
        Label { anchors { left: sign.visible ? sign.right : parent.left; right: tail.left; rightMargin: Style.stepItem; verticalCenter: parent.verticalCenter }
            text: line.text; font.pixelSize: Style.caption * details.big; font.weight: line.strong ? Font.DemiBold : Font.Normal; dim: line.strong ? 1 : Style.textDim; elide: line.mono ? Text.ElideRight : Text.ElideMiddle
            tracked: !line.mono; font.family: line.mono ? Style.monoFamily : Style.uiFamily }
        Label { id: tail; anchors { right: button.visible ? button.left : parent.right; rightMargin: button.visible ? Style.stepSnug : 0; verticalCenter: parent.verticalCenter } width: Math.min(implicitWidth, line.width * 0.5); text: line.end; font.pixelSize: Style.caption * details.big; font.weight: Font.Normal; horizontalAlignment: Text.AlignRight; color: line.bad ? Theme.dangerText : Theme.withAlpha(Theme.foreground, Style.textDim) }
        TextAct { id: button; visible: line.act !== ""; anchors { right: parent.right; rightMargin: Style.focusGap + Style.focusWidth; verticalCenter: parent.verticalCenter } inset: Style.stepItem; text: line.act; enabled: details.store.busy === ""; onClicked: line.pressed() }
    }
    Scroller {
        anchors.fill: parent
        foot: Style.stepItem
        Flow {
            width: details.width
            spacing: Style.stepRegionWide
            Column {
                width: details.each
                Head { text: details.agent?.observed ? Words.tr("Folder") : Words.tr("You asked") }
                Label { visible: !details.agent?.observed; width: parent.width; wrapMode: Text.Wrap; maximumLineCount: 4; text: details.k && details.k.goal !== "" ? details.k.goal : Words.tr("It did not say"); font.pixelSize: Style.body * details.big; font.weight: Font.Normal }
                Label { width: parent.width; topPadding: Style.stepSnug; font.pixelSize: Style.caption * details.big; font.weight: Font.Normal; dim: Style.textDim; elide: Text.ElideMiddle
                    text: details.agent ? details.agent.dir.replace(Quickshell.env("HOME"), "~") : "" }
                Label { width: parent.width; visible: text !== ""; wrapMode: Text.Wrap; font.pixelSize: Style.caption * details.big; font.weight: Font.Normal; dim: Style.textDim
                    text: details.agent?.observed ? (details.deaf ? Words.tr("Connect to see commands and file changes. This adds hooks to the agent’s settings.") : Words.tr("Only process information is available for this session.")) : details.agent && !details.agent.hears ? Words.tr("It does not say what it does, so this is read from its folder.") : "" }
                Label {
                    width: parent.width; visible: text !== ""; topPadding: Style.stepSnug
                    text: details.store && !details.agent?.observed ? details.store.resources(details.agent) : ""
                    font.pixelSize: Style.caption * details.big
                }
                Row {
                    visible: details.agent !== null && !details.store.past
                    topPadding: Style.stepSnug; x: -Style.stepGroup
                    TextAct { visible: !!details.agent && !!details.agent.window && !details.agent.over; text: Words.tr("Go to it"); onClicked: details.store.goTo(details.agent) }
                    TextAct { visible: details.deaf; text: Words.tr("Connect it"); enabled: details.store.busy === ""; onClicked: details.store.connect(details.agent.agent) }
                    TextAct { visible: !!details.k && details.k.files.length > 0; text: Words.tr("Review"); onClicked: details.store.review(details.agent) }
                }
            }
            Column {
                visible: details.plan.length > 0; width: details.each
                Head { text: Words.tr("Its steps") }
                Repeater { model: details.plan; delegate: Line { required property var modelData; mark: modelData.state === "completed" ? "✓" : modelData.state === "in_progress" ? "●" : "·"; markInk: modelData.state === "in_progress" ? Theme.accentText : Theme.foreground; text: modelData.text; strong: modelData.state === "in_progress" } }
            }
            Column {
                visible: details.runs.length > 0; width: details.each
                Head { text: Words.tr("It ran") }
                Repeater { model: details.runs; delegate: Line { required property var modelData; mono: true; text: modelData.what; end: words.outcome(modelData); bad: modelData.state === "bad" } }
            }
            Column {
                visible: details.leftover.length > 0; width: details.each
                Head { text: Words.tr("Outside its project") }
                Repeater { model: details.leftover.slice(0, 8); delegate: Line {
                    required property var modelData
                    readonly property var o: modelData
                    text: o.name + (o.how === "likely" ? " · " + Words.tr("most likely its") : "")
                    end: o.kind === "app" ? (o.port ? Words.tr("port {n}", { n: o.port }) : Words.tr("open")) : o.kind === "home" ? Words.tr("your own setting") : Words.size(o.size)
                    act: o.kind === "app" ? Words.tr("Quit") : o.kind === "home" ? (o.back ? Words.tr("Put it back") : "") : o.used ? "" : Words.tr("Clear")
                    onPressed: { if (o.kind === "app") details.store.quit(o); else if (o.kind === "home") details.store.restore(o); else details.store.clear([o]); }
                } }
            }
        }
    }
}
